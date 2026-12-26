{% macro assert_jobs_reprocess_window_hours(expected) %}
  {% set actual = dbt_bigquery_monitoring.dbt_bigquery_monitoring_variable_jobs_reprocess_window_hours() %}
  {% if actual != expected %}
    {% do exceptions.raise_compiler_error(
      "Expected jobs_reprocess_window_hours " ~ expected ~ " but got " ~ actual
    ) %}
  {% endif %}
{% endmacro %}
