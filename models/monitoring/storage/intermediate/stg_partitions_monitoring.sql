{{
   config(
    materialized='table',
    )
}}
WITH partition_expirations AS (
  SELECT
table_catalog,
table_schema,
table_name,
SAFE_CAST(option_value AS INT64) AS partition_expiration_days
  FROM {{ ref('information_schema_table_options') }}
  WHERE option_name = 'partition_expiration_days'
),

integer_range_tables AS (
  SELECT
table_catalog,
table_schema,
table_name,
TRUE AS is_integer_range
  FROM {{ ref('information_schema_tables') }}
  {#- Line breaks in descriptions are escaped in the DDL, so only the clause starts a line #}
  WHERE REGEXP_CONTAINS(ddl, r'(?m)^PARTITION BY RANGE_BUCKET\(')
),

typed_partitions AS (
  SELECT
    p.*,
    {#- An integer range ID such as 202612 also reads as a month, so the DDL decides first.
        The length of the ID decides only if it is also a valid date. #}
    CASE
      WHEN i.is_integer_range THEN 'INTEGER'
      WHEN REGEXP_CONTAINS(p.partition_id, r'^[0-9]{4}$') AND SAFE.PARSE_TIMESTAMP('%Y', p.partition_id) IS NOT NULL THEN 'YEAR'
      WHEN REGEXP_CONTAINS(p.partition_id, r'^[0-9]{6}$') AND SAFE.PARSE_TIMESTAMP('%Y%m', p.partition_id) IS NOT NULL THEN 'MONTH'
      WHEN REGEXP_CONTAINS(p.partition_id, r'^[0-9]{8}$') AND SAFE.PARSE_TIMESTAMP('%Y%m%d', p.partition_id) IS NOT NULL THEN 'DAY'
      WHEN REGEXP_CONTAINS(p.partition_id, r'^[0-9]{10}$') AND SAFE.PARSE_TIMESTAMP('%Y%m%d%H', p.partition_id) IS NOT NULL THEN 'HOUR'
      ELSE 'INTEGER'
    END AS partition_type
  FROM {{ ref('information_schema_partitions') }} AS p
  LEFT JOIN integer_range_tables AS i USING (table_catalog, table_schema, table_name)
  {#- Leaves out unpartitioned tables, __NULL__ and __UNPARTITIONED__ #}
  WHERE REGEXP_CONTAINS(p.partition_id, r'^-?[0-9]+$')
)

SELECT
  p.table_catalog AS project_id,
  p.table_schema AS dataset_id,
  p.table_name AS table_id,
  p.partition_type,
  e.partition_expiration_days,
  {#- Integer IDs have different lengths, so compare them as numbers: '20' is before '100' #}
  MIN_BY(p.partition_id, SAFE_CAST(p.partition_id AS INT64)) AS earliest_partition_id,
  MAX_BY(p.partition_id, SAFE_CAST(p.partition_id AS INT64)) AS latest_partition_id,
  COUNT(p.partition_id) AS partition_count,
  SUM(p.total_logical_bytes) AS sum_total_logical_bytes,
  MAX(p.last_modified_time) AS max_last_updated_time
FROM typed_partitions AS p
LEFT JOIN partition_expirations AS e USING (table_catalog, table_schema, table_name)
GROUP BY ALL
