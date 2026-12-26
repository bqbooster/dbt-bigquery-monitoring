{% macro dbt_bigquery_monitoring_variable_priority(dbt_variable_name, environment_variable_name, default_value) %}
    {% set dbt_variable_value = var(dbt_variable_name, 'placeholder') %}
    {% set environment_variable_value = env_var(environment_variable_name, 'placeholder') %}

    {% if environment_variable_value != 'placeholder' %}
        {{ return(environment_variable_value) }}
    {% elif dbt_variable_value != 'placeholder' %}
        {{ return(dbt_variable_value) }}
    {% else %}
        {{ return(default_value) }}
    {% endif %}
{% endmacro %}

{#- Environment variables are strings. Compare them without case or surrounding
    spaces, so that "False" or "FALSE " turns a toggle off instead of being a
    non-empty, truthy string. Other values are returned unchanged. -#}
{% macro force_bool(value) %}
    {% set normalized = value | trim | lower if value is string else value %}
    {% if normalized == 'true' or value == true %}
        {{ return(true) }}
    {% elif normalized == 'false' or value == false %}
        {{ return(false) }}
    {% else %}
        {{ return(value) }}
    {% endif %}
{% endmacro %}

{#- Environment variables are strings. Turn a decimal number given as text into a
    number, so that arithmetic, comparisons and configs do not depend on how the
    setting was given. as_number cannot do it: dbt Core applies it only when it
    renders a whole native expression. Other values are returned unchanged. -#}
{% macro force_number(value) %}
    {% if value is not string %}
        {{ return(value) }}
    {% endif %}
    {% set text = value | trim %}
    {% set parts = text.split('.') %}
    {% set seen = namespace(digits=0, other=0) %}
    {% for char in parts | join('') %}
        {% if char in '0123456789' %}
            {% set seen.digits = seen.digits + 1 %}
        {% else %}
            {% set seen.other = seen.other + 1 %}
        {% endif %}
    {% endfor %}
    {% if seen.digits == 0 or seen.other > 0 or parts | length > 2 %}
        {{ return(value) }}
    {% elif parts | length == 2 %}
        {{ return(text | float) }}
    {% else %}
        {{ return(text | int) }}
    {% endif %}
{% endmacro %}

/* ==============================================
   GCP PROJECT AND REGION CONFIGURATION
   ============================================== */

{% macro dbt_bigquery_monitoring_variable_bq_region() %}
    {{ return(dbt_bigquery_monitoring.dbt_bigquery_monitoring_variable_priority('bq_region', 'DBT_BQ_MONITORING_REGION', 'us')) }}
{% endmacro %}

{% macro dbt_bigquery_monitoring_variable_input_gcp_projects() %}
    {{ return(dbt_bigquery_monitoring.dbt_bigquery_monitoring_variable_priority('input_gcp_projects', 'DBT_BQ_MONITORING_GCP_PROJECTS', [])) }}
{% endmacro %}

{% macro dbt_bigquery_monitoring_variable_input_datasets() %}
    {{ return(dbt_bigquery_monitoring.dbt_bigquery_monitoring_variable_priority('input_datasets', 'DBT_BQ_MONITORING_INPUT_DATASETS', [])) }}
{% endmacro %}

{% macro dbt_bigquery_monitoring_variable_partitions_table_batch_size() %}
    {% set raw_batch_size = dbt_bigquery_monitoring.dbt_bigquery_monitoring_variable_priority('partitions_table_batch_size', 'DBT_BQ_MONITORING_PARTITIONS_TABLE_BATCH_SIZE', 900) %}
    {% set batch_size = raw_batch_size | as_number | int %}
    {% if batch_size < 1 or batch_size > 1000 %}
        {% do exceptions.raise_compiler_error(
            "partitions_table_batch_size must be an integer between 1 and 1000 "
            ~ "(BigQuery INFORMATION_SCHEMA.PARTITIONS table scan limit), got: "
            ~ raw_batch_size
        ) %}
    {% endif %}
    {{ return(batch_size) }}
{% endmacro %}

/* ==============================================
   BIGQUERY PRICING CONFIGURATION
   ============================================== */

/* On-demand compute (analysis) pricing */
{% macro dbt_bigquery_monitoring_variable_use_flat_pricing() %}
    {{ return(dbt_bigquery_monitoring.force_bool(dbt_bigquery_monitoring.dbt_bigquery_monitoring_variable_priority('use_flat_pricing', 'DBT_BQ_MONITORING_USE_FLAT_PRICING', true))) }}
{% endmacro %}

{% macro dbt_bigquery_monitoring_variable_per_billed_tb_price() %}
    {{ return(dbt_bigquery_monitoring.force_number(dbt_bigquery_monitoring.dbt_bigquery_monitoring_variable_priority('per_billed_tb_price', 'DBT_BQ_MONITORING_PER_BILLED_TB_PRICE', 6.25))) }}
{% endmacro %}

{#- Informational only: shown in dbt_bigquery_monitoring_options, never subtracted from a cost.
    The free tier applies per billing account and month, which a job cost cannot reflect. -#}
{% macro dbt_bigquery_monitoring_variable_free_tb_per_month() %}
    {{ return(dbt_bigquery_monitoring.force_number(dbt_bigquery_monitoring.dbt_bigquery_monitoring_variable_priority('free_tb_per_month', 'DBT_BQ_MONITORING_FREE_TB_PER_MONTH', 1))) }}
{% endmacro %}

/* Capacity compute (analysis) pricing */
{% macro dbt_bigquery_monitoring_variable_hourly_slot_price() %}
    {{ return(dbt_bigquery_monitoring.force_number(dbt_bigquery_monitoring.dbt_bigquery_monitoring_variable_priority('hourly_slot_price', 'DBT_BQ_MONITORING_HOURLY_SLOT_PRICE', 0.04))) }}
{% endmacro %}

{#-
  Off by default. While off, every job uses hourly_slot_price (0.04 unless overridden),
  which is the historical flat slot-hour rate.
  Calls are package-qualified so a root-project run-operation can render the rate.
-#}
{% macro dbt_bigquery_monitoring_variable_use_edition_slot_pricing() %}
    {{ return(dbt_bigquery_monitoring.force_bool(dbt_bigquery_monitoring.dbt_bigquery_monitoring_variable_priority('use_edition_slot_pricing', 'DBT_BQ_MONITORING_USE_EDITION_SLOT_PRICING', false))) }}
{% endmacro %}

{% macro dbt_bigquery_monitoring_variable_slot_pricing_plan() %}
    {{ return(dbt_bigquery_monitoring.dbt_bigquery_monitoring_variable_priority('slot_pricing_plan', 'DBT_BQ_MONITORING_SLOT_PRICING_PLAN', 'pay_as_you_go')) }}
{% endmacro %}

{% macro dbt_bigquery_monitoring_variable_standard_payg_slot_price() %}
    {{ return(dbt_bigquery_monitoring.force_number(dbt_bigquery_monitoring.dbt_bigquery_monitoring_variable_priority('standard_payg_slot_price', 'DBT_BQ_MONITORING_STANDARD_PAYG_SLOT_PRICE', 0.04))) }}
{% endmacro %}

{% macro dbt_bigquery_monitoring_variable_standard_commitment_1y_slot_price() %}
    {{ return(dbt_bigquery_monitoring.force_number(dbt_bigquery_monitoring.dbt_bigquery_monitoring_variable_priority('standard_commitment_1y_slot_price', 'DBT_BQ_MONITORING_STANDARD_COMMITMENT_1Y_SLOT_PRICE', 0.036))) }}
{% endmacro %}

{% macro dbt_bigquery_monitoring_variable_standard_commitment_3y_slot_price() %}
    {{ return(dbt_bigquery_monitoring.force_number(dbt_bigquery_monitoring.dbt_bigquery_monitoring_variable_priority('standard_commitment_3y_slot_price', 'DBT_BQ_MONITORING_STANDARD_COMMITMENT_3Y_SLOT_PRICE', 0.032))) }}
{% endmacro %}

{% macro dbt_bigquery_monitoring_variable_enterprise_payg_slot_price() %}
    {{ return(dbt_bigquery_monitoring.force_number(dbt_bigquery_monitoring.dbt_bigquery_monitoring_variable_priority('enterprise_payg_slot_price', 'DBT_BQ_MONITORING_ENTERPRISE_PAYG_SLOT_PRICE', 0.06))) }}
{% endmacro %}

{% macro dbt_bigquery_monitoring_variable_enterprise_commitment_1y_slot_price() %}
    {{ return(dbt_bigquery_monitoring.force_number(dbt_bigquery_monitoring.dbt_bigquery_monitoring_variable_priority('enterprise_commitment_1y_slot_price', 'DBT_BQ_MONITORING_ENTERPRISE_COMMITMENT_1Y_SLOT_PRICE', 0.048))) }}
{% endmacro %}

{% macro dbt_bigquery_monitoring_variable_enterprise_commitment_3y_slot_price() %}
    {{ return(dbt_bigquery_monitoring.force_number(dbt_bigquery_monitoring.dbt_bigquery_monitoring_variable_priority('enterprise_commitment_3y_slot_price', 'DBT_BQ_MONITORING_ENTERPRISE_COMMITMENT_3Y_SLOT_PRICE', 0.036))) }}
{% endmacro %}

{% macro dbt_bigquery_monitoring_variable_enterprise_plus_payg_slot_price() %}
    {{ return(dbt_bigquery_monitoring.force_number(dbt_bigquery_monitoring.dbt_bigquery_monitoring_variable_priority('enterprise_plus_payg_slot_price', 'DBT_BQ_MONITORING_ENTERPRISE_PLUS_PAYG_SLOT_PRICE', 0.10))) }}
{% endmacro %}

{% macro dbt_bigquery_monitoring_variable_enterprise_plus_commitment_1y_slot_price() %}
    {{ return(dbt_bigquery_monitoring.force_number(dbt_bigquery_monitoring.dbt_bigquery_monitoring_variable_priority('enterprise_plus_commitment_1y_slot_price', 'DBT_BQ_MONITORING_ENTERPRISE_PLUS_COMMITMENT_1Y_SLOT_PRICE', 0.08))) }}
{% endmacro %}

{% macro dbt_bigquery_monitoring_variable_enterprise_plus_commitment_3y_slot_price() %}
    {{ return(dbt_bigquery_monitoring.force_number(dbt_bigquery_monitoring.dbt_bigquery_monitoring_variable_priority('enterprise_plus_commitment_3y_slot_price', 'DBT_BQ_MONITORING_ENTERPRISE_PLUS_COMMITMENT_3Y_SLOT_PRICE', 0.06))) }}
{% endmacro %}

/* Storage pricing */
{% macro dbt_bigquery_monitoring_variable_active_logical_storage_gb_price() %}
    {{ return(dbt_bigquery_monitoring.force_number(dbt_bigquery_monitoring.dbt_bigquery_monitoring_variable_priority('active_logical_storage_gb_price', 'DBT_BQ_MONITORING_ACTIVE_LOGICAL_STORAGE_GB_PRICE', 0.02))) }}
{% endmacro %}

{% macro dbt_bigquery_monitoring_variable_long_term_logical_storage_gb_price() %}
    {{ return(dbt_bigquery_monitoring.force_number(dbt_bigquery_monitoring.dbt_bigquery_monitoring_variable_priority('long_term_logical_storage_gb_price', 'DBT_BQ_MONITORING_LONG_TERM_LOGICAL_STORAGE_GB_PRICE', 0.01))) }}
{% endmacro %}

{% macro dbt_bigquery_monitoring_variable_active_physical_storage_gb_price() %}
    {{ return(dbt_bigquery_monitoring.force_number(dbt_bigquery_monitoring.dbt_bigquery_monitoring_variable_priority('active_physical_storage_gb_price', 'DBT_BQ_MONITORING_ACTIVE_PHYSICAL_STORAGE_GB_PRICE', 0.04))) }}
{% endmacro %}

{% macro dbt_bigquery_monitoring_variable_long_term_physical_storage_gb_price() %}
    {{ return(dbt_bigquery_monitoring.force_number(dbt_bigquery_monitoring.dbt_bigquery_monitoring_variable_priority('long_term_physical_storage_gb_price', 'DBT_BQ_MONITORING_LONG_TERM_PHYSICAL_STORAGE_GB_PRICE', 0.02))) }}
{% endmacro %}

{#- Informational only: shown in dbt_bigquery_monitoring_options, never subtracted from a cost.
    The free tier applies per billing account and month, which a table cost cannot reflect. -#}
{% macro dbt_bigquery_monitoring_variable_free_storage_gb_per_month() %}
    {{ return(dbt_bigquery_monitoring.force_number(dbt_bigquery_monitoring.dbt_bigquery_monitoring_variable_priority('free_storage_gb_per_month', 'DBT_BQ_MONITORING_FREE_STORAGE_GB_PER_MONTH', 10))) }}
{% endmacro %}

/* BI Engine pricing */
{#- Informational only: shown in dbt_bigquery_monitoring_options, no model computes a BI Engine cost. -#}
{% macro dbt_bigquery_monitoring_variable_bi_engine_gb_hourly_price() %}
    {{ return(dbt_bigquery_monitoring.force_number(dbt_bigquery_monitoring.dbt_bigquery_monitoring_variable_priority('bi_engine_gb_hourly_price', 'DBT_BQ_MONITORING_BI_ENGINE_GB_HOURLY_PRICE', 0.0416))) }}
{% endmacro %}

/* ==============================================
   TIME WINDOW CONFIGURATION
   ============================================== */

/* The number of days to look back for regular tables, you might use up to 180 days usually */
{% macro dbt_bigquery_monitoring_variable_lookback_window_days() %}
    {{ return(dbt_bigquery_monitoring.force_number(dbt_bigquery_monitoring.dbt_bigquery_monitoring_variable_priority('lookback_window_days', 'DBT_BQ_MONITORING_LOOKBACK_WINDOW_DAYS', 7))) }}
{% endmacro %}

{#
  Days of history loaded by project_by_project_table on the first build and on
  full refresh, and the furthest incremental catch-up. Hourly partitioned
  inserts cannot exceed 4000 partitions (166 * 24 = 3984). Default 166 keeps
  the previous hard-coded window. This is independent of lookback_window_days.
#}
{% macro dbt_bigquery_monitoring_variable_initial_backfill_days() %}
    {% set raw_days = dbt_bigquery_monitoring.dbt_bigquery_monitoring_variable_priority('initial_backfill_days', 'DBT_BQ_MONITORING_INITIAL_BACKFILL_DAYS', 166) %}
    {% set parsed = namespace(days=none) %}
    {#- Env vars arrive as strings. Reject blanks, signs, and decimals before int(). -#}
    {% if raw_days is string %}
        {% set text = raw_days | trim %}
        {% set digits_ok = namespace(ok=(text | length > 0)) %}
        {% for char in text %}
            {% if char not in '0123456789' %}
                {% set digits_ok.ok = false %}
            {% endif %}
        {% endfor %}
        {% if not digits_ok.ok %}
            {% do exceptions.raise_compiler_error(
                "initial_backfill_days must be an integer from 1 to 166, got: " ~ raw_days
            ) %}
        {% endif %}
        {% set parsed.days = text | int %}
    {% elif raw_days is boolean or raw_days is none or raw_days is not number %}
        {% do exceptions.raise_compiler_error(
            "initial_backfill_days must be an integer from 1 to 166, got: " ~ raw_days
        ) %}
    {% elif raw_days != (raw_days | int) %}
        {% do exceptions.raise_compiler_error(
            "initial_backfill_days must be an integer from 1 to 166, got: " ~ raw_days
        ) %}
    {% else %}
        {% set parsed.days = raw_days | int %}
    {% endif %}
    {% if parsed.days < 1 or parsed.days > 166 %}
        {% do exceptions.raise_compiler_error(
            "initial_backfill_days must be an integer from 1 to 166 "
            ~ "(BigQuery allows 4000 partitions per hourly INSERT; 166 days is 3984 hours), got: "
            ~ raw_days
        ) %}
    {% endif %}
    {{ return(parsed.days) }}
{% endmacro %}

{#
  Days of history kept by table_reference_incremental, which gives
  unused_tables its last_used_date. Defaults to lookback_window_days. A shorter
  retention would expire days that read_heavy_tables and write_only_tables read.
#}
{% macro dbt_bigquery_monitoring_variable_table_reference_retention_days() %}
    {% set lookback_days = dbt_bigquery_monitoring.dbt_bigquery_monitoring_variable_lookback_window_days() %}
    {% set raw_days = dbt_bigquery_monitoring.dbt_bigquery_monitoring_variable_priority('table_reference_retention_days', 'DBT_BQ_MONITORING_TABLE_REFERENCE_RETENTION_DAYS', none) %}
    {% if raw_days is none %}
        {{ return(lookback_days) }}
    {% endif %}
    {#- Env vars arrive as strings. The round trip rejects blanks, decimals, and text. -#}
    {% set text = raw_days | string | trim %}
    {% set days = text | int(default=0) %}
    {% if days | string != text or days < lookback_days | int %}
        {% do exceptions.raise_compiler_error(
            "table_reference_retention_days must be an integer greater than or equal to lookback_window_days ("
            ~ lookback_days ~ "), got: " ~ raw_days
        ) %}
    {% endif %}
    {{ return(days) }}
{% endmacro %}

{#
  Hours before the last loaded partition that every incremental run of the job
  tables reads and rewrites again, so that a job still running during a run is
  counted once it is done. 0 (default) keeps the run on the last partition only.
#}
{% macro dbt_bigquery_monitoring_variable_jobs_reprocess_window_hours() %}
    {% set raw_hours = dbt_bigquery_monitoring.dbt_bigquery_monitoring_variable_priority('jobs_reprocess_window_hours', 'DBT_BQ_MONITORING_JOBS_REPROCESS_WINDOW_HOURS', 0) %}
    {% set max_hours = (dbt_bigquery_monitoring.dbt_bigquery_monitoring_variable_lookback_window_days() | int) * 24 %}
    {#- Env vars arrive as strings. The round trip rejects blanks, decimals, and text. -#}
    {% set text = raw_hours | string | trim %}
    {% set hours = text | int(default=-1) %}
    {% if hours | string != text or hours < 0 or hours > max_hours %}
        {% do exceptions.raise_compiler_error(
            "jobs_reprocess_window_hours must be an integer from 0 to 24 * lookback_window_days ("
            ~ max_hours ~ "), got: " ~ raw_hours
        ) %}
    {% endif %}
    {{ return(hours) }}
{% endmacro %}

/* Billing data can be late, a safe window is to refresh data for the past 3 days */
{% macro dbt_bigquery_monitoring_variable_lookback_incremental_billing_window_days() %}
    {{ return(dbt_bigquery_monitoring.force_number(dbt_bigquery_monitoring.dbt_bigquery_monitoring_variable_priority('lookback_incremental_billing_window_days', 'DBT_BQ_MONITORING_LOOKBACK_INCREMENTAL_BILLING_WINDOW_DAYS', 3))) }}
{% endmacro %}

/* ==============================================
   PROJECT OUTPUT CONFIGURATION
   ============================================== */

{#- Materialization of the datamarts built as tables by default. Incremental and
    intermediate models hold history, and the other datamarts are always views. -#}
{% macro dbt_bigquery_monitoring_variable_output_materialization() %}
    {% set materialization = dbt_bigquery_monitoring.dbt_bigquery_monitoring_variable_priority('output_materialization', 'DBT_BQ_MONITORING_OUTPUT_MATERIALIZATION', 'table') %}
    {% if materialization not in ['table', 'view'] %}
        {% do exceptions.raise_compiler_error(
            "output_materialization must be 'table' or 'view', got: " ~ materialization
        ) %}
    {% endif %}
    {{ return(materialization) }}
{% endmacro %}

{% macro dbt_bigquery_monitoring_variable_output_limit_size() %}
    {{ return(dbt_bigquery_monitoring.force_number(dbt_bigquery_monitoring.dbt_bigquery_monitoring_variable_priority('output_limit_size', 'DBT_BQ_MONITORING_OUTPUT_LIMIT_SIZE', 1000))) }}
{% endmacro %}

{% macro dbt_bigquery_monitoring_variable_output_partition_expiration_days() %}
    {{ return(dbt_bigquery_monitoring.force_number(dbt_bigquery_monitoring.dbt_bigquery_monitoring_variable_priority('output_partition_expiration_days', 'DBT_BQ_MONITORING_TABLE_EXPIRATION_DAYS', 365))) }}
{% endmacro %}

{% macro dbt_bigquery_monitoring_variable_use_copy_partitions() %}
    {{ return(dbt_bigquery_monitoring.force_bool(dbt_bigquery_monitoring.dbt_bigquery_monitoring_variable_priority('use_copy_partitions', 'DBT_BQ_MONITORING_USE_COPY_PARTITIONS', true))) }}
{% endmacro %}

{% macro dbt_bigquery_monitoring_variable_google_information_schema_model_materialization() %}
    {{ return(dbt_bigquery_monitoring.dbt_bigquery_monitoring_variable_priority('google_information_schema_model_materialization', 'DBT_BQ_MONITORING_GOOGLE_INFORMATION_SCHEMA_MODELS_MATERIALIZATION', 'placeholder')) }}
{% endmacro %}

/* ==============================================
   GCP BILLING EXPORT CONFIGURATION
   Required for storage cost monitoring over time
   ============================================== */

{% macro dbt_bigquery_monitoring_variable_enable_gcp_billing_export() %}
    {{ return(dbt_bigquery_monitoring.force_bool(dbt_bigquery_monitoring.dbt_bigquery_monitoring_variable_priority('enable_gcp_billing_export', 'DBT_BQ_MONITORING_ENABLE_GCP_BILLING_EXPORT', false))) }}
{% endmacro %}

{% macro dbt_bigquery_monitoring_variable_gcp_billing_export_storage_project() %}
    {{ return(dbt_bigquery_monitoring.dbt_bigquery_monitoring_variable_priority('gcp_billing_export_storage_project', 'DBT_BQ_MONITORING_GCP_BILLING_EXPORT_STORAGE_PROJECT', 'placeholder')) }}
{% endmacro %}

{% macro dbt_bigquery_monitoring_variable_gcp_billing_export_dataset() %}
    {{ return(dbt_bigquery_monitoring.dbt_bigquery_monitoring_variable_priority('gcp_billing_export_dataset', 'DBT_BQ_MONITORING_GCP_BILLING_EXPORT_DATASET', 'placeholder')) }}
{% endmacro %}

{% macro dbt_bigquery_monitoring_variable_gcp_billing_export_table() %}
    {{ return(dbt_bigquery_monitoring.dbt_bigquery_monitoring_variable_priority('gcp_billing_export_table', 'DBT_BQ_MONITORING_GCP_BILLING_EXPORT_TABLE', 'placeholder')) }}
{% endmacro %}

/* ==============================================
   GCP BIGQUERY AUDIT LOGS CONFIGURATION
   Alternative to INFORMATION_SCHEMA.JOBS
   ============================================== */

{% macro dbt_bigquery_monitoring_variable_enable_gcp_bigquery_audit_logs() %}
    {{ return(dbt_bigquery_monitoring.force_bool(dbt_bigquery_monitoring.dbt_bigquery_monitoring_variable_priority('enable_gcp_bigquery_audit_logs', 'DBT_BQ_MONITORING_GCP_BIGQUERY_AUDIT_LOGS', false))) }}
{% endmacro %}

{% macro dbt_bigquery_monitoring_variable_gcp_bigquery_audit_logs_storage_project() %}
    {{ return(dbt_bigquery_monitoring.dbt_bigquery_monitoring_variable_priority('gcp_bigquery_audit_logs_storage_project', 'DBT_BQ_MONITORING_GCP_BIGQUERY_AUDIT_LOGS_STORAGE_PROJECT', 'placeholder')) }}
{% endmacro %}

{% macro dbt_bigquery_monitoring_variable_gcp_bigquery_audit_logs_dataset() %}
    {{ return(dbt_bigquery_monitoring.dbt_bigquery_monitoring_variable_priority('gcp_bigquery_audit_logs_dataset', 'DBT_BQ_MONITORING_GCP_BIGQUERY_AUDIT_LOGS_DATASET', 'placeholder')) }}
{% endmacro %}

{% macro dbt_bigquery_monitoring_variable_gcp_bigquery_audit_logs_table() %}
    {{ return(dbt_bigquery_monitoring.dbt_bigquery_monitoring_variable_priority('gcp_bigquery_audit_logs_table', 'DBT_BQ_MONITORING_GCP_BIGQUERY_AUDIT_LOGS_TABLE', 'cloudaudit_googleapis_com_data_access')) }}
{% endmacro %}

{% macro dbt_bigquery_monitoring_variable_should_combine_audit_logs_and_information_schema() %}
    {{ return(dbt_bigquery_monitoring.force_bool(dbt_bigquery_monitoring.dbt_bigquery_monitoring_variable_priority('should_combine_audit_logs_and_information_schema', 'DBT_BQ_MONITORING_SHOULD_COMBINE_AUDIT_LOGS_AND_INFORMATION_SCHEMA', false))) }}
{% endmacro %}

/* ==============================================
   EXPERIMENTAL / PREVIEW FIELDS CONFIGURATION
   ============================================== */

{% macro dbt_bigquery_monitoring_variable_enable_experimental_fields() %}
    {{ return(dbt_bigquery_monitoring.force_bool(dbt_bigquery_monitoring.dbt_bigquery_monitoring_variable_priority('enable_experimental_fields', 'DBT_BQ_MONITORING_ENABLE_EXPERIMENTAL_FIELDS', false))) }}
{% endmacro %}

{% macro dbt_bigquery_monitoring_variable_enable_preview_fields() %}
    {{ return(dbt_bigquery_monitoring.dbt_bigquery_monitoring_variable_enable_experimental_fields()) }}
{% endmacro %}


{% macro dbt_bigquery_monitoring_variable_enable_principal_subject() %}
    {{ return(dbt_bigquery_monitoring.force_bool(dbt_bigquery_monitoring.dbt_bigquery_monitoring_variable_priority('enable_principal_subject', 'DBT_BQ_MONITORING_ENABLE_PRINCIPAL_SUBJECT', dbt_bigquery_monitoring.dbt_bigquery_monitoring_variable_enable_experimental_fields()))) }}
{% endmacro %}

{% macro dbt_bigquery_monitoring_variable_enable_reservation_group_path() %}
    {{ return(dbt_bigquery_monitoring.force_bool(dbt_bigquery_monitoring.dbt_bigquery_monitoring_variable_priority('enable_reservation_group_path', 'DBT_BQ_MONITORING_ENABLE_RESERVATION_GROUP_PATH', dbt_bigquery_monitoring.dbt_bigquery_monitoring_variable_enable_experimental_fields()))) }}
{% endmacro %}


{% macro dbt_bigquery_monitoring_variable_enable_materialized_view_statistics() %}
    {{ return(dbt_bigquery_monitoring.force_bool(dbt_bigquery_monitoring.dbt_bigquery_monitoring_variable_priority('enable_materialized_view_statistics', 'DBT_BQ_MONITORING_ENABLE_MATERIALIZED_VIEW_STATISTICS', dbt_bigquery_monitoring.dbt_bigquery_monitoring_variable_enable_experimental_fields()))) }}
{% endmacro %}

{% macro dbt_bigquery_monitoring_variable_enable_total_services_sku_slot_ms() %}
    {{ return(dbt_bigquery_monitoring.force_bool(dbt_bigquery_monitoring.dbt_bigquery_monitoring_variable_priority('enable_total_services_sku_slot_ms', 'DBT_BQ_MONITORING_ENABLE_TOTAL_SERVICES_SKU_SLOT_MS', dbt_bigquery_monitoring.dbt_bigquery_monitoring_variable_enable_experimental_fields()))) }}
{% endmacro %}

{% macro get_variable_resolution_info(dbt_var_name, env_var_name, default_value) %}
    {% set env_var = env_var(env_var_name, 'NOT_SET') %}
    {% set dbt_var = var(dbt_var_name, 'NOT_SET') %}

    {% if env_var != 'NOT_SET' %}
        {% set resolution = 'environment variable: ' + env_var_name %}
        {% set value = env_var %}
    {% elif dbt_var != 'NOT_SET' %}
        {% set resolution = 'dbt variable: ' + dbt_var_name %}
        {% set value = dbt_var %}
    {% else %}
        {% set resolution = 'default value' %}
        {% set value = default_value %}
    {% endif %}

    {% set result = {'value': value, 'resolution': resolution} %}
    {{ return(result) }}
{% endmacro %}

{% macro debug_dbt_bigquery_monitoring_variables() %}
    {{ log("[dbt-bigquery-monitoring] === DBT BigQuery Monitoring Variables Debug ===", info=True) }}

    {# Define variables configuration for debugging #}
    {#- These toggles fall back to enable_experimental_fields when unset. -#}
    {% set experimental_fields_default = dbt_bigquery_monitoring.dbt_bigquery_monitoring_variable_enable_experimental_fields() %}
    {% set variable_configs = [
        {'dbt_var': 'bq_region', 'env_var': 'DBT_BQ_MONITORING_REGION', 'default': 'us', 'format': 'string'},
        {'dbt_var': 'input_gcp_projects', 'env_var': 'DBT_BQ_MONITORING_GCP_PROJECTS', 'default': [], 'format': 'string'},
        {'dbt_var': 'input_datasets', 'env_var': 'DBT_BQ_MONITORING_INPUT_DATASETS', 'default': [], 'format': 'string'},
        {'dbt_var': 'partitions_table_batch_size', 'env_var': 'DBT_BQ_MONITORING_PARTITIONS_TABLE_BATCH_SIZE', 'default': 900, 'format': 'string'},
        {'dbt_var': 'use_flat_pricing', 'env_var': 'DBT_BQ_MONITORING_USE_FLAT_PRICING', 'default': true, 'format': 'string'},
        {'dbt_var': 'per_billed_tb_price', 'env_var': 'DBT_BQ_MONITORING_PER_BILLED_TB_PRICE', 'default': 6.25, 'format': 'string'},
        {'dbt_var': 'free_tb_per_month', 'env_var': 'DBT_BQ_MONITORING_FREE_TB_PER_MONTH', 'default': 1, 'format': 'string'},
        {'dbt_var': 'hourly_slot_price', 'env_var': 'DBT_BQ_MONITORING_HOURLY_SLOT_PRICE', 'default': 0.04, 'format': 'string'},
        {'dbt_var': 'use_edition_slot_pricing', 'env_var': 'DBT_BQ_MONITORING_USE_EDITION_SLOT_PRICING', 'default': false, 'format': 'string'},
        {'dbt_var': 'slot_pricing_plan', 'env_var': 'DBT_BQ_MONITORING_SLOT_PRICING_PLAN', 'default': 'pay_as_you_go', 'format': 'string'},
        {'dbt_var': 'standard_payg_slot_price', 'env_var': 'DBT_BQ_MONITORING_STANDARD_PAYG_SLOT_PRICE', 'default': 0.04, 'format': 'string'},
        {'dbt_var': 'standard_commitment_1y_slot_price', 'env_var': 'DBT_BQ_MONITORING_STANDARD_COMMITMENT_1Y_SLOT_PRICE', 'default': 0.036, 'format': 'string'},
        {'dbt_var': 'standard_commitment_3y_slot_price', 'env_var': 'DBT_BQ_MONITORING_STANDARD_COMMITMENT_3Y_SLOT_PRICE', 'default': 0.032, 'format': 'string'},
        {'dbt_var': 'enterprise_payg_slot_price', 'env_var': 'DBT_BQ_MONITORING_ENTERPRISE_PAYG_SLOT_PRICE', 'default': 0.06, 'format': 'string'},
        {'dbt_var': 'enterprise_commitment_1y_slot_price', 'env_var': 'DBT_BQ_MONITORING_ENTERPRISE_COMMITMENT_1Y_SLOT_PRICE', 'default': 0.048, 'format': 'string'},
        {'dbt_var': 'enterprise_commitment_3y_slot_price', 'env_var': 'DBT_BQ_MONITORING_ENTERPRISE_COMMITMENT_3Y_SLOT_PRICE', 'default': 0.036, 'format': 'string'},
        {'dbt_var': 'enterprise_plus_payg_slot_price', 'env_var': 'DBT_BQ_MONITORING_ENTERPRISE_PLUS_PAYG_SLOT_PRICE', 'default': 0.10, 'format': 'string'},
        {'dbt_var': 'enterprise_plus_commitment_1y_slot_price', 'env_var': 'DBT_BQ_MONITORING_ENTERPRISE_PLUS_COMMITMENT_1Y_SLOT_PRICE', 'default': 0.08, 'format': 'string'},
        {'dbt_var': 'enterprise_plus_commitment_3y_slot_price', 'env_var': 'DBT_BQ_MONITORING_ENTERPRISE_PLUS_COMMITMENT_3Y_SLOT_PRICE', 'default': 0.06, 'format': 'string'},
        {'dbt_var': 'active_logical_storage_gb_price', 'env_var': 'DBT_BQ_MONITORING_ACTIVE_LOGICAL_STORAGE_GB_PRICE', 'default': 0.02, 'format': 'string'},
        {'dbt_var': 'long_term_logical_storage_gb_price', 'env_var': 'DBT_BQ_MONITORING_LONG_TERM_LOGICAL_STORAGE_GB_PRICE', 'default': 0.01, 'format': 'string'},
        {'dbt_var': 'active_physical_storage_gb_price', 'env_var': 'DBT_BQ_MONITORING_ACTIVE_PHYSICAL_STORAGE_GB_PRICE', 'default': 0.04, 'format': 'string'},
        {'dbt_var': 'long_term_physical_storage_gb_price', 'env_var': 'DBT_BQ_MONITORING_LONG_TERM_PHYSICAL_STORAGE_GB_PRICE', 'default': 0.02, 'format': 'string'},
        {'dbt_var': 'free_storage_gb_per_month', 'env_var': 'DBT_BQ_MONITORING_FREE_STORAGE_GB_PER_MONTH', 'default': 10, 'format': 'string'},
        {'dbt_var': 'bi_engine_gb_hourly_price', 'env_var': 'DBT_BQ_MONITORING_BI_ENGINE_GB_HOURLY_PRICE', 'default': 0.0416, 'format': 'string'},
        {'dbt_var': 'lookback_window_days', 'env_var': 'DBT_BQ_MONITORING_LOOKBACK_WINDOW_DAYS', 'default': 7, 'format': 'string'},
        {'dbt_var': 'initial_backfill_days', 'env_var': 'DBT_BQ_MONITORING_INITIAL_BACKFILL_DAYS', 'default': 166, 'format': 'string'},
        {'dbt_var': 'table_reference_retention_days', 'env_var': 'DBT_BQ_MONITORING_TABLE_REFERENCE_RETENTION_DAYS', 'default': dbt_bigquery_monitoring.dbt_bigquery_monitoring_variable_lookback_window_days(), 'format': 'string'},
        {'dbt_var': 'jobs_reprocess_window_hours', 'env_var': 'DBT_BQ_MONITORING_JOBS_REPROCESS_WINDOW_HOURS', 'default': 0, 'format': 'string'},
        {'dbt_var': 'lookback_incremental_billing_window_days', 'env_var': 'DBT_BQ_MONITORING_LOOKBACK_INCREMENTAL_BILLING_WINDOW_DAYS', 'default': 3, 'format': 'string'},
        {'dbt_var': 'output_materialization', 'env_var': 'DBT_BQ_MONITORING_OUTPUT_MATERIALIZATION', 'default': 'table', 'format': 'string'},
        {'dbt_var': 'output_limit_size', 'env_var': 'DBT_BQ_MONITORING_OUTPUT_LIMIT_SIZE', 'default': 1000, 'format': 'string'},
        {'dbt_var': 'output_partition_expiration_days', 'env_var': 'DBT_BQ_MONITORING_TABLE_EXPIRATION_DAYS', 'default': 365, 'format': 'string'},
        {'dbt_var': 'use_copy_partitions', 'env_var': 'DBT_BQ_MONITORING_USE_COPY_PARTITIONS', 'default': true, 'format': 'string'},
        {'dbt_var': 'google_information_schema_model_materialization', 'env_var': 'DBT_BQ_MONITORING_GOOGLE_INFORMATION_SCHEMA_MODELS_MATERIALIZATION', 'default': 'placeholder', 'format': 'string'},
        {'dbt_var': 'enable_gcp_billing_export', 'env_var': 'DBT_BQ_MONITORING_ENABLE_GCP_BILLING_EXPORT', 'default': false, 'format': 'string'},
        {'dbt_var': 'gcp_billing_export_storage_project', 'env_var': 'DBT_BQ_MONITORING_GCP_BILLING_EXPORT_STORAGE_PROJECT', 'default': 'placeholder', 'format': 'string'},
        {'dbt_var': 'gcp_billing_export_dataset', 'env_var': 'DBT_BQ_MONITORING_GCP_BILLING_EXPORT_DATASET', 'default': 'placeholder', 'format': 'string'},
        {'dbt_var': 'gcp_billing_export_table', 'env_var': 'DBT_BQ_MONITORING_GCP_BILLING_EXPORT_TABLE', 'default': 'placeholder', 'format': 'string'},
        {'dbt_var': 'enable_gcp_bigquery_audit_logs', 'env_var': 'DBT_BQ_MONITORING_GCP_BIGQUERY_AUDIT_LOGS', 'default': false, 'format': 'string'},
        {'dbt_var': 'gcp_bigquery_audit_logs_storage_project', 'env_var': 'DBT_BQ_MONITORING_GCP_BIGQUERY_AUDIT_LOGS_STORAGE_PROJECT', 'default': 'placeholder', 'format': 'string'},
        {'dbt_var': 'gcp_bigquery_audit_logs_dataset', 'env_var': 'DBT_BQ_MONITORING_GCP_BIGQUERY_AUDIT_LOGS_DATASET', 'default': 'placeholder', 'format': 'string'},
        {'dbt_var': 'gcp_bigquery_audit_logs_table', 'env_var': 'DBT_BQ_MONITORING_GCP_BIGQUERY_AUDIT_LOGS_TABLE', 'default': 'cloudaudit_googleapis_com_data_access', 'format': 'string'},
        {'dbt_var': 'should_combine_audit_logs_and_information_schema', 'env_var': 'DBT_BQ_MONITORING_SHOULD_COMBINE_AUDIT_LOGS_AND_INFORMATION_SCHEMA', 'default': false, 'format': 'string'},
        {'dbt_var': 'enable_experimental_fields', 'env_var': 'DBT_BQ_MONITORING_ENABLE_EXPERIMENTAL_FIELDS', 'default': false, 'format': 'string'},
        {'dbt_var': 'enable_principal_subject', 'env_var': 'DBT_BQ_MONITORING_ENABLE_PRINCIPAL_SUBJECT', 'default': experimental_fields_default, 'format': 'string'},
        {'dbt_var': 'enable_reservation_group_path', 'env_var': 'DBT_BQ_MONITORING_ENABLE_RESERVATION_GROUP_PATH', 'default': experimental_fields_default, 'format': 'string'},
        {'dbt_var': 'enable_total_services_sku_slot_ms', 'env_var': 'DBT_BQ_MONITORING_ENABLE_TOTAL_SERVICES_SKU_SLOT_MS', 'default': experimental_fields_default, 'format': 'string'},
        {'dbt_var': 'enable_materialized_view_statistics', 'env_var': 'DBT_BQ_MONITORING_ENABLE_MATERIALIZED_VIEW_STATISTICS', 'default': experimental_fields_default, 'format': 'string'}
    ] %}

    {# Loop through all variables and log their resolution info #}
    {% for config in variable_configs %}
        {% set var_info = dbt_bigquery_monitoring.get_variable_resolution_info(config.dbt_var, config.env_var, config.default) %}
        {{ log("[dbt-bigquery-monitoring] " + config.dbt_var + ": " + var_info.value | string + " (resolved from " + var_info.resolution + ")", info=True) }}
    {% endfor %}

    {{ log("[dbt-bigquery-monitoring] === End Debug ===", info=True) }}

{% endmacro %}
