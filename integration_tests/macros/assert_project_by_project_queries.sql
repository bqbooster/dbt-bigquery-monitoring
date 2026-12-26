{% macro assert_project_by_project_queries(query, expected) %}
  {% set actual = dbt_bigquery_monitoring.project_by_project_queries(query, dbt_bigquery_monitoring.project_list()) %}
  {% if actual != expected %}
    {% do exceptions.raise_compiler_error(
      "Expected project queries " ~ (expected | tojson) ~ " but got " ~ (actual | tojson)
    ) %}
  {% endif %}
{% endmacro %}
