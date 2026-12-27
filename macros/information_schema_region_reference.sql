{#
  Return the region part of a region-scoped INFORMATION_SCHEMA name, qualified
  with the project that runs the job: `my-execution-project`.`region-us`.

  An unqualified `region-us` already reads that project, so this names the same
  data. The name must be there for views: BigQuery refuses to store a view with
  an unqualified reference when the job runs in another project than the one
  that stores the view (`execution_project` differs from `project`).

  Project mode replaces this project with each input project, see
  information_schema_region_query_for_project().
#}
{% macro information_schema_region_reference() %}
  {{ return(
    dbt_bigquery_monitoring.information_schema_execution_project_prefix()
    ~ dbt_bigquery_monitoring.information_schema_region_identifier(
      dbt_bigquery_monitoring.dbt_bigquery_monitoring_variable_bq_region()
    )
    ~ '`'
  ) }}
{% endmacro %}

{# dbt Core sets target.execution_project to the storage project when the profile
   omits it. dbt Fusion leaves it empty, and also runs the jobs in the storage
   project. #}
{% macro information_schema_execution_project_prefix() %}
  {% set project = dbt_bigquery_monitoring.information_schema_project_identifier(
    target.execution_project or target.project
  ) %}
  {{ return('`' ~ project ~ '`.`region-') }}
{% endmacro %}

{# Make a query on a region-scoped INFORMATION_SCHEMA view read the given project
   instead of the execution project. Unqualified references are accepted too. #}
{% macro information_schema_region_query_for_project(query, project) %}
  {{ return(
    query
    | replace(dbt_bigquery_monitoring.information_schema_execution_project_prefix(), '`region-')
    | replace('`region-', '`' ~ project | trim ~ '`.`region-')
  ) }}
{% endmacro %}
