{{
   config(
    materialized='incremental',
    incremental_strategy = 'insert_overwrite',
    on_schema_change='append_new_columns',
    partition_by={
      "field": "hour",
      "data_type": "timestamp",
      "copy_partitions": dbt_bigquery_monitoring_variable_use_copy_partitions()
    },
    enabled = dbt_bigquery_monitoring_variable_enable_gcp_billing_export(),
    partition_expiration_days = dbt_bigquery_monitoring_variable_output_partition_expiration_days()
    )
}}
SELECT
    TIMESTAMP_TRUNC(usage_start_time, HOUR) AS hour,
    sku.description AS compute_type,
    COALESCE(SUM(cost), 0) AS compute_cost,
    {{ currency_to_symbol('currency') }} AS currency_symbol
FROM {{ ref('gcp_billing_export_resource_v1') }}
WHERE
((service.description = 'BigQuery' AND LOWER(sku.description) LIKE '%analysis%')
OR (service.description IN ('BigQuery Reservation API', 'BigQuery BI Engine')))
{% if is_incremental() %}
{#- The table is partitioned by day and insert_overwrite replaces whole days.
    The max partition value is the latest hour, so start the window at midnight to
    rebuild the oldest day from all of its hours. #}
AND TIMESTAMP_TRUNC(usage_start_time, HOUR) >= TIMESTAMP_TRUNC(TIMESTAMP_SUB(
  {{ coalesce_dbt_max_partition('TIMESTAMP_TRUNC(CURRENT_TIMESTAMP(), HOUR)') }},
  INTERVAL {{ dbt_bigquery_monitoring_variable_lookback_incremental_billing_window_days() }} DAY), DAY)
{% endif %}
GROUP BY ALL
