{{ config(materialized=dbt_bigquery_monitoring_materialization(), partition_by={'field': 'job_start_time', 'data_type': 'timestamp', 'granularity': 'hour'}, partition_expiration_days=180) }}
{# More details about base table in https://cloud.google.com/bigquery/docs/information-schema-shared-dataset-usage -#}
{# Required role/permissions: 

      To get the permission that
      you need to query the INFORMATION_SCHEMA.SHARED_DATASET_USAGE view,

      ask your administrator to grant you the
    BigQuery Data Owner  (roles/bigquery.dataOwner) IAM role on your source project.






  For more information about granting roles, see Manage access to projects, folders, and organizations.



        This predefined role contains the
        bigquery.datasets.listSharedDatasetUsage
        permission,
         which is required to
        query the INFORMATION_SCHEMA.SHARED_DATASET_USAGE view.






        You might also be able to get
          this permission
        with custom roles or
        other predefined roles.

 -#}

SELECT
project_id,
dataset_id,
table_id,
data_exchange_id,
listing_id,
job_start_time,
job_end_time,
job_id,
job_project_number,
job_location,
linked_project_number,
linked_dataset_id,
subscriber_org_number,
subscriber_org_display_name,
{%- if dbt_bigquery_monitoring_variable_enable_principal_subject() %}job_principal_subject,{%- endif %}
num_rows_processed,
total_bytes_processed,
shared_resource_id,
shared_resource_type,
referenced_tables
FROM `region-{{ dbt_bigquery_monitoring_variable_bq_region() }}`.`INFORMATION_SCHEMA`.`SHARED_DATASET_USAGE`
