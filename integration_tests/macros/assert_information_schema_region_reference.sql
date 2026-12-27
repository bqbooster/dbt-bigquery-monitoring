{% macro assert_information_schema_region_reference(expected) %}
  {% set actual = dbt_bigquery_monitoring.information_schema_region_reference() %}
  {% if actual != expected %}
    {% do exceptions.raise_compiler_error("Expected " ~ expected ~ " but got " ~ actual) %}
  {% endif %}
{% endmacro %}
