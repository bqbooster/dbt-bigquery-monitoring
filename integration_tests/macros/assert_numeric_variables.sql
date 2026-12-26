{#- Checks force_number on numbers and text, then every numeric variable against
    `expected`, a mapping of variable name to number. -#}
{% macro assert_numeric_variables(expected) %}
  {% set cases = [
    [7, 7], [6.25, 6.25], ['7', 7], [' 7 ', 7], ['0', 0], ['6.25', 6.25], ['0.10', 0.1], ['.5', 0.5],
    ['', ''], ['.', '.'], ['1.2.3', '1.2.3'], ['abc', 'abc'], ['-1', '-1'], ['1e3', '1e3']
  ] %}
  {% for case in cases %}
    {% set actual = dbt_bigquery_monitoring.force_number(case[0]) %}
    {% if actual != case[1] or (actual is string) != (case[1] is string) %}
      {% do exceptions.raise_compiler_error(
        "force_number(" ~ case[0] ~ ") returned " ~ actual ~ ", expected " ~ case[1]
      ) %}
    {% endif %}
  {% endfor %}
  {% for name, value in expected.items() %}
    {% set actual = dbt_bigquery_monitoring['dbt_bigquery_monitoring_variable_' ~ name]() %}
    {% if actual is string or actual != value or actual + 1 != value + 1 %}
      {% do exceptions.raise_compiler_error(
        name ~ " resolved to " ~ actual ~ " (text: " ~ (actual is string) ~ "), expected " ~ value
      ) %}
    {% endif %}
  {% endfor %}
{% endmacro %}
