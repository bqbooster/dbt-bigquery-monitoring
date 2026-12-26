{#- Double-quoted BigQuery string holding the text of `value`. Backslashes and
    double quotes are escaped, for example in a JSON list given as an environment
    variable. -#}
{% macro sql_string_literal(value) -%}
"{{ value | string | replace('\\', '\\\\') | replace('"', '\\"') }}"
{%- endmacro %}
