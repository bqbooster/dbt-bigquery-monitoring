{#- Checks force_bool on string and boolean inputs, then a toggle read from
    DBT_BQ_MONITORING_ENABLE_GCP_BILLING_EXPORT, against `expected_toggle`. -#}
{% macro assert_force_bool(expected_toggle) %}
  {% set cases = [
    ['true', true], ['True', true], ['TRUE', true], [' true ', true], [true, true],
    ['false', false], ['False', false], ['FALSE', false], [' false', false], [false, false],
    ['placeholder', 'placeholder'], [7, 7]
  ] %}
  {% for case in cases %}
    {% set actual = dbt_bigquery_monitoring.force_bool(case[0]) %}
    {% if actual != case[1] or (actual is sameas true) != (case[1] is sameas true) %}
      {% do exceptions.raise_compiler_error(
        "force_bool(" ~ case[0] ~ ") returned " ~ actual ~ ", expected " ~ case[1]
      ) %}
    {% endif %}
  {% endfor %}
  {% set toggle = dbt_bigquery_monitoring.dbt_bigquery_monitoring_variable_enable_gcp_billing_export() %}
  {% if toggle is not sameas expected_toggle %}
    {% do exceptions.raise_compiler_error(
      "enable_gcp_billing_export resolved to " ~ toggle ~ ", expected " ~ expected_toggle
    ) %}
  {% endif %}
{% endmacro %}
