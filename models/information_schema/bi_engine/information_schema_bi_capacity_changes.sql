{{ config(materialized=dbt_bigquery_monitoring_materialization()) }}
{# More details about base table in https://cloud.google.com/bigquery/docs/information-schema-bi-capacity-changes -#}
{# Required role/permissions: To query the INFORMATION_SCHEMA.BI_CAPACITY_CHANGES view, you need the
bigquery.bireservations.get Identity and Access Management (IAM) permission for
BI Engine reservations.For more information about BigQuery permissions, see
Access control with IAM. -#}

SELECT
change_timestamp,
project_id,
project_number,
bi_capacity_name,
size,
user_email,
preferred_tables
FROM {{ information_schema_region_reference() }}.`INFORMATION_SCHEMA`.`BI_CAPACITY_CHANGES`
