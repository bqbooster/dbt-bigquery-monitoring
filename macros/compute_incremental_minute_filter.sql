{#
  Limit incremental insert_overwrite models built from minute rows to the
  partitions at or after the current max partition.

  granularity must match the model's partition_by granularity. insert_overwrite
  replaces whole partitions, and _dbt_max_partition is the max value of the
  partition column, not the start of its partition. On a day-partitioned hour
  table, truncating it to the hour would rebuild the current day partition
  from the latest hour only and drop the earlier hours of that day.
#}
{% macro compute_incremental_minute_filter(timestamp_column='minute', granularity='HOUR') %}
  {% if is_incremental() %}
  WHERE {{ timestamp_column }} >= {{ get_partition_timestamp(granularity) }}
  {% endif %}
{% endmacro %}
