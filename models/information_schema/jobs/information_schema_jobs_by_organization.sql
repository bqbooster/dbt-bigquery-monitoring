{{ config(materialized=dbt_bigquery_monitoring_materialization(), enabled=false, tags=["dbt-bigquery-monitoring-information-schema-by-organization"], partition_by={'field': 'creation_time', 'data_type': 'timestamp', 'granularity': 'hour'}, partition_expiration_days=180) }}
{# More details about base table in https://cloud.google.com/bigquery/docs/information-schema-jobs-by-organization -#}
{# Required role/permissions: 

      To get the permission that
      you need to query the INFORMATION_SCHEMA.JOBS_BY_ORGANIZATION view,

      ask your administrator to grant you the
    BigQuery Resource Viewer  (roles/bigquery.resourceViewer) IAM role on your organization.






  For more information about granting roles, see Manage access to projects, folders, and organizations.



        This predefined role contains the
        bigquery.jobs.listAll
        permission,
         which is required to
        query the INFORMATION_SCHEMA.JOBS_BY_ORGANIZATION view.






        You might also be able to get
          this permission
        with custom roles or
        other predefined roles.

The schema table is only available to users with defined Google Cloud
organizations.
For more information about BigQuery permissions, see
Access control with IAM.
 -#}

SELECT
bi_engine_statistics,
cache_hit,
copy_job_statistics,
creation_time,
destination_table,
end_time,
error_result,
global_query_info,
job_id,
job_stages,
job_type,
labels,
object_storage_stats,
parent_job_id,
priority,
project_id,
project_number,
referenced_tables,
referenced_logical_views,
reservation_id,
{%- if dbt_bigquery_monitoring_variable_enable_reservation_group_path() %}reservation_group_path,{%- endif %}
edition,
session_info,
start_time,
state,
statement_type,
timeline,
total_bytes_billed,
total_bytes_processed,
total_modified_partitions,
total_slot_ms,
{%- if dbt_bigquery_monitoring_variable_enable_total_services_sku_slot_ms() %}total_services_sku_slot_ms,{%- endif %}
transaction_id,
user_email,
{%- if dbt_bigquery_monitoring_variable_enable_principal_subject() %}principal_subject,{%- endif %}
transferred_bytes,
{%- if dbt_bigquery_monitoring_variable_enable_materialized_view_statistics() %}materialized_view_statistics,{%- endif %}
metadata_cache_statistics,
search_statistics,
query_dialect,
continuous,
vector_search_statistics,
external_service_costs,
continuous_query_info,
job_creation_reason,
ml_statistics,
query_info
FROM `region-{{ dbt_bigquery_monitoring_variable_bq_region() }}`.`INFORMATION_SCHEMA`.`JOBS_BY_ORGANIZATION`
