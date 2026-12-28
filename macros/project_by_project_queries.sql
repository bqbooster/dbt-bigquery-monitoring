{#
  Return the queries that cover every project of the list.

  A query on a `region-...` view reads one project, so it is returned once per
  project, with that project in place of the execution project. Any other query
  (a ref, or datasets already listed with their project) covers all of them:
  running it per project would repeat each of its rows once per project.
#}
{% macro project_by_project_queries(query, projects) %}
  {% if '`region-' not in query %}
    {{ return([query]) }}
  {% endif %}
  {% set queries = [] %}
  {% for project in projects %}
    {% do queries.append(dbt_bigquery_monitoring.information_schema_region_query_for_project(query, project)) %}
  {% endfor %}
  {{ return(queries) }}
{% endmacro %}
