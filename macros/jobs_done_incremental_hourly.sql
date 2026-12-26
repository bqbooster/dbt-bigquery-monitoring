{#- This intermediate model aims to return already done jobs that in the lookback window or starting the last partial partitions.
    The downstream jobs will use that model to aggregate all finished jobs as pending/running jobs metrics will evolve
    So the lookback is based on the max partition of the downstream model
#}

{#
  Returns the lower boundary timestamp when no data is available.
  Default granularity is HOUR so existing jobs incrementals keep the same compiled SQL.
#}
{% macro lower_boundary_no_data(granularity='HOUR') -%}
    TIMESTAMP_SUB(
        TIMESTAMP_TRUNC(CURRENT_TIMESTAMP(), {{ granularity }}),
        INTERVAL {{ dbt_bigquery_monitoring_variable_lookback_window_days() }} DAY
    )
{%- endmacro %}

{#
  Use when an incremental predicate subtracts from `_dbt_max_partition`.
  An empty target leaves that symbol NULL; without a fallback the predicate matches nothing.
#}
{% macro coalesce_dbt_max_partition(null_fallback) -%}
COALESCE(_dbt_max_partition, {{ null_fallback }})
{%- endmacro %}

{#
  Returns the partition timestamp.
  Default granularity is HOUR so existing jobs incrementals keep the same compiled SQL.
#}
{% macro get_partition_timestamp(granularity='HOUR') -%}
    TIMESTAMP_TRUNC(
        CASE
            WHEN _dbt_max_partition IS NULL THEN {{ lower_boundary_no_data(granularity) }}
            ELSE _dbt_max_partition
        END,
        {{ granularity }}
    )
{%- endmacro %}

{#
  Start of the first partition fully covered by a source that keeps `days` days.
  The partition before it is only partly covered.
#}
{% macro first_whole_partition(days, granularity='HOUR') -%}
    TIMESTAMP_ADD(
        TIMESTAMP_TRUNC(TIMESTAMP_SUB(CURRENT_TIMESTAMP(), INTERVAL {{ days }} DAY), {{ granularity }}),
        INTERVAL 1 {{ granularity }}
    )
{%- endmacro %}

{#
  Lower bound of an incremental run when jobs_reprocess_window_hours is set.

  insert_overwrite replaces whole partitions with what the run reads, so the
  window never starts before source_start, the first partition that the source
  still covers in full. LEAST keeps the usual start (the last partition) when it
  is older than that, for example after a long pause.
#}
{% macro get_reprocess_window_start(granularity='HOUR', source_start=none) -%}
    LEAST(
        {{ get_partition_timestamp(granularity) }},
        TIMESTAMP_TRUNC(
            GREATEST(
                TIMESTAMP_SUB(
                    {{ get_partition_timestamp('HOUR') }},
                    INTERVAL {{ dbt_bigquery_monitoring_variable_jobs_reprocess_window_hours() }} HOUR
                ),
                {{ source_start or first_whole_partition(dbt_bigquery_monitoring_variable_lookback_window_days() | int, granularity) }}
            ),
            {{ granularity }}
        )
    )
{%- endmacro %}

{% macro get_partition_logic(granularity='HOUR', source_start=none) -%}
  {% if is_incremental() %}
    {{ get_reprocess_window_start(granularity, source_start) if dbt_bigquery_monitoring_variable_jobs_reprocess_window_hours() > 0 else get_partition_timestamp(granularity) }}
  {% else %}
    {{ lower_boundary_no_data(granularity) }}
  {% endif %}
{%- endmacro %}

{#
  Returns done jobs within the specified time boundaries.
#}
{#-
  select_list limits the columns read from jobs_with_cost. The default keeps
  the historical SELECT * for existing rollups.

  partition_field is the jobs_with_cost column that the model's partitions come
  from. With audit logs, `hour` is the hour of the log entry, which is later than
  creation_time. A reprocessed `hour` partition must be read by `hour`: a filter
  on creation_time would drop the jobs created before the window and logged in it.
  source_start keeps 2 days of margin for queue and run time, so that every job of
  a rewritten `hour` was created inside the lookback of jobs_with_cost.
-#}
{% macro jobs_done_incremental_hourly(select_list=none, partition_field='hour') -%}
{%- set reprocess_by_log_hour = (
    partition_field == 'hour'
    and is_incremental()
    and dbt_bigquery_monitoring_variable_enable_gcp_bigquery_audit_logs()
    and dbt_bigquery_monitoring_variable_jobs_reprocess_window_hours() > 0
) -%}
    (
      {% if select_list is none %}
      SELECT *
      {% else %}
      SELECT
        {{ select_list }}
      {% endif %}
      FROM {{ ref('jobs_with_cost') }}
      WHERE
          {%- if reprocess_by_log_hour %}
            hour >= {{ get_partition_logic('HOUR', first_whole_partition((dbt_bigquery_monitoring_variable_lookback_window_days() | int) - 2)) }}
          {%- else %}
          {#- the table already exists, we read logs are above latest max partition or above lookback window #}
            creation_time >= {{ get_partition_logic() }}
            {#- and if we enabled audit logs, we pushback to 6h before because of the potential delay of audit logs #}
            {% if dbt_bigquery_monitoring_variable_enable_gcp_bigquery_audit_logs() %}
            AND hour >= TIMESTAMP_SUB(
                           TIMESTAMP_TRUNC({{ get_partition_logic() }}, HOUR),
                           INTERVAL 6 HOUR
                        )
            {% endif %}
          {%- endif %}
            AND state = 'DONE'
    )
{%- endmacro %}
