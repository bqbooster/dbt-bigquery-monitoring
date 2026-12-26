{{
   config(
    materialized=dbt_bigquery_monitoring_variable_output_materialization(),
    )
}}

{%- set option_macros = {
  'bq_region': dbt_bigquery_monitoring_variable_bq_region(),
  'input_gcp_projects': dbt_bigquery_monitoring_variable_input_gcp_projects(),
  'input_datasets': dbt_bigquery_monitoring_variable_input_datasets(),
  'use_flat_pricing': dbt_bigquery_monitoring_variable_use_flat_pricing(),
  'per_billed_tb_price': dbt_bigquery_monitoring_variable_per_billed_tb_price(),
  'free_tb_per_month': dbt_bigquery_monitoring_variable_free_tb_per_month(),
  'hourly_slot_price': dbt_bigquery_monitoring_variable_hourly_slot_price(),
  'use_edition_slot_pricing': dbt_bigquery_monitoring_variable_use_edition_slot_pricing(),
  'slot_pricing_plan': dbt_bigquery_monitoring_variable_slot_pricing_plan(),
  'standard_payg_slot_price': dbt_bigquery_monitoring_variable_standard_payg_slot_price(),
  'standard_commitment_1y_slot_price': dbt_bigquery_monitoring_variable_standard_commitment_1y_slot_price(),
  'standard_commitment_3y_slot_price': dbt_bigquery_monitoring_variable_standard_commitment_3y_slot_price(),
  'enterprise_payg_slot_price': dbt_bigquery_monitoring_variable_enterprise_payg_slot_price(),
  'enterprise_commitment_1y_slot_price': dbt_bigquery_monitoring_variable_enterprise_commitment_1y_slot_price(),
  'enterprise_commitment_3y_slot_price': dbt_bigquery_monitoring_variable_enterprise_commitment_3y_slot_price(),
  'enterprise_plus_payg_slot_price': dbt_bigquery_monitoring_variable_enterprise_plus_payg_slot_price(),
  'enterprise_plus_commitment_1y_slot_price': dbt_bigquery_monitoring_variable_enterprise_plus_commitment_1y_slot_price(),
  'enterprise_plus_commitment_3y_slot_price': dbt_bigquery_monitoring_variable_enterprise_plus_commitment_3y_slot_price(),
  'active_logical_storage_gb_price': dbt_bigquery_monitoring_variable_active_logical_storage_gb_price(),
  'long_term_logical_storage_gb_price': dbt_bigquery_monitoring_variable_long_term_logical_storage_gb_price(),
  'active_physical_storage_gb_price': dbt_bigquery_monitoring_variable_active_physical_storage_gb_price(),
  'long_term_physical_storage_gb_price': dbt_bigquery_monitoring_variable_long_term_physical_storage_gb_price(),
  'free_storage_gb_per_month': dbt_bigquery_monitoring_variable_free_storage_gb_per_month(),
  'bi_engine_gb_hourly_price': dbt_bigquery_monitoring_variable_bi_engine_gb_hourly_price(),
  'lookback_window_days': dbt_bigquery_monitoring_variable_lookback_window_days(),
  'table_reference_retention_days': dbt_bigquery_monitoring_variable_table_reference_retention_days(),
  'jobs_reprocess_window_hours': dbt_bigquery_monitoring_variable_jobs_reprocess_window_hours(),
  'output_materialization': dbt_bigquery_monitoring_variable_output_materialization(),
  'output_limit_size': dbt_bigquery_monitoring_variable_output_limit_size(),
} %}

{% for option, macro in option_macros.items() %}
SELECT
"{{ option }}" AS option_label,
{{ dbt_bigquery_monitoring.sql_string_literal(macro) }} AS option_value
{% if not loop.last %}
UNION ALL
{% endif %}
{% endfor %}
