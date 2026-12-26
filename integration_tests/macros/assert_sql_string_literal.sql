{% macro assert_sql_string_literal() %}
  {% set cases = [
    ['us', '"us"'],
    [7, '"7"'],
    [[], '"[]"'],
    [['project-a'], '"[\'project-a\']"'],
    ['["project-a","project-b"]', '"[\\"project-a\\",\\"project-b\\"]"'],
    ['a\\b', '"a\\\\b"']
  ] %}
  {% for case in cases %}
    {% set actual = dbt_bigquery_monitoring.sql_string_literal(case[0]) | trim %}
    {% if actual != case[1] %}
      {% do exceptions.raise_compiler_error(
        "sql_string_literal(" ~ case[0] ~ ") returned " ~ actual ~ ", expected " ~ case[1]
      ) %}
    {% endif %}
  {% endfor %}
{% endmacro %}
