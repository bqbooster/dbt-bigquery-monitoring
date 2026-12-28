{#- Build the model once per input project (project mode), as a view.

    With an explicit `google_information_schema_model_materialization`, project mode
    can leave the INFORMATION_SCHEMA models ephemeral. Their SQL is then inlined here,
    and it names the execution project only: project_by_project_view reads each input
    project instead. Region mode reads the execution project, so a plain view is enough.
 -#}
{% macro materialized_as_view_if_explicit_projects() -%}
  {%- set google_information_schema_model_materialization = dbt_bigquery_monitoring_materialization() %}
  {% if project_list() | length > 0 and google_information_schema_model_materialization != 'project_by_project_table' %}
    {{ return('project_by_project_view') }}
  {% else %}
    {{ return('view') }}
  {% endif %}
{%- endmacro %}
