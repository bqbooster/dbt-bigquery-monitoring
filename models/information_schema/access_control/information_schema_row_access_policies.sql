{{ config(materialized=dbt_bigquery_monitoring_materialization(), enabled=false) }}
{# More details about base table in https://cloud.google.com/bigquery/docs/information-schema-row-access-policies -#}
{# Required role/permissions: 

      To get the permissions that
      you need to query the INFORMATION_SCHEMA.ROW_ACCESS_POLICIES view,

      ask your administrator to grant you the
    following IAM roles on the dataset or project:


BigQuery Data Owner  (roles/bigquery.dataOwner)
BigQuery Admin  (roles/bigquery.admin)
BigQuery Security Admin  (roles/bigquery.securityAdmin)



  For more information about granting roles, see Manage access to projects, folders, and organizations.




          These predefined roles contain

        the permissions required to query the INFORMATION_SCHEMA.ROW_ACCESS_POLICIES view. To see the exact permissions that are
        required, expand the Required permissions section:



Required permissions
The following permissions are required to query the INFORMATION_SCHEMA.ROW_ACCESS_POLICIES view:


bigquery.rowAccessPolicies.get


bigquery.rowAccessPolicies.list



        You might also be able to get
          these permissions
        with custom roles or
        other predefined roles.
      For more information about IAM roles and permissions in
BigQuery, see
Predefined roles and permissions. -#}

SELECT
table_catalog,
table_schema,
table_name,
row_access_policy_name,
filter_predicate,
creation_time,
last_modified_time
FROM `region-{{ dbt_bigquery_monitoring_variable_bq_region() }}`.`INFORMATION_SCHEMA`.`ROW_ACCESS_POLICIES`
