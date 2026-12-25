{{ config(materialized=dbt_bigquery_monitoring_materialization()) }}
{# More details about base table in https://cloud.google.com/bigquery/docs/information-schema-schemata-replicas-by-failover-reservation -#}
{# Required role/permissions: 

      To get the permission that
      you need to query the INFORMATION_SCHEMA.SCHEMATA_REPLICAS_BY_FAILOVER_RESERVATION view,

      ask your administrator to grant you the
    BigQuery Resource Viewer  (roles/bigquery.resourceViewer) IAM role on the project.






  For more information about granting roles, see Manage access to projects, folders, and organizations.



        This predefined role contains the
        bigquery.reservations.listFailoverDatasets
        permission,
         which is required to
        query the INFORMATION_SCHEMA.SCHEMATA_REPLICAS_BY_FAILOVER_RESERVATION view.






        You might also be able to get
          this permission
        with custom roles or
        other predefined roles.

 -#}

SELECT
failover_reservation_project_id,
failover_reservation_name,
catalog_name,
schema_name,
replica_name,
location,
replica_primary_assigned,
replica_primary_assignment_complete,
creation_time,
creation_complete,
replication_time,
sync_status,
replica_primary_assignment_time,
replica_primary_assignment_completion_time
FROM `region-{{ dbt_bigquery_monitoring_variable_bq_region() }}`.`INFORMATION_SCHEMA`.`SCHEMATA_REPLICAS_BY_FAILOVER_RESERVATION`
