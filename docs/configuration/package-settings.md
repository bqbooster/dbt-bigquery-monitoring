---
sidebar_position: 5.4
slug: /configuration/package-settings
---

# Customizing the package settings

This page is the full variable reference for the package.

- Start with the [configuration guide](/configuration) to pick your mode and enable data sources.
- Use the [configuration matrix](/configuration#configuration-matrix) to verify required and optional variables.
- Follow the [quickstart](/quickstart) for a first-run walkthrough.

Set these variables under `vars:` in your `dbt_project.yml`, with `--vars` on the command line, or as environment variables.
An environment variable wins over a dbt variable, which wins over the package default (see [variable priority order](/configuration#variable-priority-order)).
Run `dbt run-operation debug_dbt_bigquery_monitoring_variables` to print the resolved value of each variable.

## Environment

| Variable | Environment Variable | Description | Default |
|----------|-------------------|-------------|---------|
| `input_gcp_projects` | `DBT_BQ_MONITORING_GCP_PROJECTS` | List of GCP projects to monitor | `[]` |
| `input_datasets` | `DBT_BQ_MONITORING_INPUT_DATASETS` | Optional `project.dataset` values that limit dataset-scanned `INFORMATION_SCHEMA` models | `[]` |
| `bq_region` | `DBT_BQ_MONITORING_REGION` | Region where the monitored projects are located | `us` |

`information_schema_jobs_by_project` is enabled in region mode and project mode. [BigQuery documents `INFORMATION_SCHEMA.JOBS` and `INFORMATION_SCHEMA.JOBS_BY_PROJECT` as the same view](https://cloud.google.com/bigquery/docs/information-schema-jobs). In project mode each enabled model is materialized, so the by-project model repeats the jobs scan. No model in this package refs `information_schema_jobs_by_project`. Folder and organization jobs models are `enabled: false` inside their generated SQL. To skip the by-project model, set `+enabled: false` on it in the root project, as in the [configuration guide](/configuration#project-mode). That override is a YAML boolean.

### `input_datasets` examples

Use `input_datasets` when you want to skip automatic dataset discovery
for dataset-scanned `INFORMATION_SCHEMA` models. Set one
`project.dataset` string or a list of `project.dataset` values in
`dbt_project.yml`. If you leave it empty, the package auto-discovers
datasets.

If you use `DBT_BQ_MONITORING_INPUT_DATASETS`, pass a single
`project.dataset` string. List-style environment variable values are not
parsed for this setting, so use `dbt_project.yml` or `--vars` for
multiple datasets.

When `input_datasets` is empty and `input_gcp_projects` is set, discovery
reads each project's `region-<bq_region>.INFORMATION_SCHEMA.SCHEMATA`
and returns project-qualified dataset names (`` `project`.`dataset` ``).
A project with no datasets in that region contributes nothing. If listing
one project fails (for example, missing `bigquery.datasets.get`), that
project is skipped and the error is logged. Discovery fails only when
every input project fails. The lookup only reads `SCHEMATA`; it does not
write a table, so it still runs where BigQuery rejects DML. With no project list, discovery uses the
execution project's region. An explicit `input_datasets` list skips
discovery. Dataset-scoped models (`PARTITIONS`, `KEY_COLUMN_USAGE`,
`CONSTRAINT_COLUMN_USAGE`, `SEARCH_INDEXES*`) then query those datasets.

```yml
# dbt_project.yml
vars:
  input_datasets: 'sample-project.sample_dataset'
```

```yml
# dbt_project.yml
vars:
  input_datasets:
    - 'sample-project.sample_dataset'
    - 'sample-project.second_dataset'
```

## Pricing

| Variable | Environment Variable | Description | Default |
|----------|-------------------|-------------|---------|
| `use_flat_pricing` | `DBT_BQ_MONITORING_USE_FLAT_PRICING` | When `true`, `query_cost` is the slot-based `flat_pricing_query_cost` (see [edition-aware slot pricing](#edition-aware-slot-pricing)). When `false`, `query_cost` is the on-demand `ondemand_query_cost` (`per_billed_tb_price` per billed TB). Both columns stay available in `jobs_with_cost` | `true` |
| `per_billed_tb_price` | `DBT_BQ_MONITORING_PER_BILLED_TB_PRICE` | Price in US dollars per billed TB of data processed | `6.25` |
| `free_tb_per_month` | `DBT_BQ_MONITORING_FREE_TB_PER_MONTH` | Free on-demand compute quota in TB per month. Only shown in `dbt_bigquery_monitoring_options`; cost models do not subtract it | `1` |
| `hourly_slot_price` | `DBT_BQ_MONITORING_HOURLY_SLOT_PRICE` | Hourly price in US dollars per slot per hour. This is the rate used for every job while edition pricing is off | `0.04` |
| `use_edition_slot_pricing` | `DBT_BQ_MONITORING_USE_EDITION_SLOT_PRICING` | When on, price slot-hours from the job `edition`. When off, every job uses `hourly_slot_price` | `false` |
| `slot_pricing_plan` | `DBT_BQ_MONITORING_SLOT_PRICING_PLAN` | Plan used when edition pricing is on: `pay_as_you_go`, `commitment_1_year`, or `commitment_3_year` | `pay_as_you_go` |
| `standard_payg_slot_price` | `DBT_BQ_MONITORING_STANDARD_PAYG_SLOT_PRICE` | Standard edition pay-as-you-go USD per slot-hour | `0.04` |
| `standard_commitment_1y_slot_price` | `DBT_BQ_MONITORING_STANDARD_COMMITMENT_1Y_SLOT_PRICE` | Standard 1-year spend-based CUD USD per slot-hour. Standard has no slot commitment | `0.036` |
| `standard_commitment_3y_slot_price` | `DBT_BQ_MONITORING_STANDARD_COMMITMENT_3Y_SLOT_PRICE` | Standard 3-year spend-based CUD USD per slot-hour | `0.032` |
| `enterprise_payg_slot_price` | `DBT_BQ_MONITORING_ENTERPRISE_PAYG_SLOT_PRICE` | Enterprise edition pay-as-you-go USD per slot-hour | `0.06` |
| `enterprise_commitment_1y_slot_price` | `DBT_BQ_MONITORING_ENTERPRISE_COMMITMENT_1Y_SLOT_PRICE` | Enterprise 1-year resource commitment USD per slot-hour | `0.048` |
| `enterprise_commitment_3y_slot_price` | `DBT_BQ_MONITORING_ENTERPRISE_COMMITMENT_3Y_SLOT_PRICE` | Enterprise 3-year resource commitment USD per slot-hour | `0.036` |
| `enterprise_plus_payg_slot_price` | `DBT_BQ_MONITORING_ENTERPRISE_PLUS_PAYG_SLOT_PRICE` | Enterprise Plus pay-as-you-go USD per slot-hour | `0.10` |
| `enterprise_plus_commitment_1y_slot_price` | `DBT_BQ_MONITORING_ENTERPRISE_PLUS_COMMITMENT_1Y_SLOT_PRICE` | Enterprise Plus 1-year resource commitment USD per slot-hour | `0.08` |
| `enterprise_plus_commitment_3y_slot_price` | `DBT_BQ_MONITORING_ENTERPRISE_PLUS_COMMITMENT_3Y_SLOT_PRICE` | Enterprise Plus 3-year resource commitment USD per slot-hour | `0.06` |
| `active_logical_storage_gb_price` | `DBT_BQ_MONITORING_ACTIVE_LOGICAL_STORAGE_GB_PRICE` | Monthly price in US dollars per active logical storage GB | `0.02` |
| `long_term_logical_storage_gb_price` | `DBT_BQ_MONITORING_LONG_TERM_LOGICAL_STORAGE_GB_PRICE` | Monthly price in US dollars per long term logical storage GB | `0.01` |
| `active_physical_storage_gb_price` | `DBT_BQ_MONITORING_ACTIVE_PHYSICAL_STORAGE_GB_PRICE` | Monthly price in US dollars per active physical storage GB | `0.04` |
| `long_term_physical_storage_gb_price` | `DBT_BQ_MONITORING_LONG_TERM_PHYSICAL_STORAGE_GB_PRICE` | Monthly price in US dollars per long term physical storage GB | `0.02` |
| `bi_engine_gb_hourly_price` | `DBT_BQ_MONITORING_BI_ENGINE_GB_HOURLY_PRICE` | Hourly price in US dollars per BI Engine GB of memory. Only shown in `dbt_bigquery_monitoring_options`; no cost model uses it | `0.0416` |
| `free_storage_gb_per_month` | `DBT_BQ_MONITORING_FREE_STORAGE_GB_PER_MONTH` | Free storage GB per month. Only shown in `dbt_bigquery_monitoring_options`; storage cost models do not subtract it | `10` |

### Edition-aware slot pricing

Off unless you set `use_edition_slot_pricing`. While it is off, `flat_pricing_query_cost` is `total_slot_ms / (1000 * 60 * 60) * hourly_slot_price`. With the default `hourly_slot_price`, that multiplier is `0.04`.

Turn it on to price each job from `INFORMATION_SCHEMA.JOBS.edition`:

| Edition | `pay_as_you_go` | `commitment_1_year` | `commitment_3_year` |
|---------|-----------------|---------------------|---------------------|
| `STANDARD` | 0.04 | 0.036 | 0.032 |
| `ENTERPRISE` | 0.06 | 0.048 | 0.036 |
| `ENTERPRISE_PLUS` | 0.10 | 0.08 | 0.06 |

Defaults are US list prices (November 2026). Standard has no slot commitment, so its commitment columns are the 1-year and 3-year spend-based CUD rates. Enterprise and Enterprise Plus commitment columns are resource-commitment rates (20% and 40% off pay-as-you-go). Override any cell with the variable in the table above. `slot_pricing_plan` selects the column for every reservation.

`NULL`, on-demand, and any other edition use `hourly_slot_price`. In audit-log-only mode `edition` is an untyped null; the enabled expression casts it to `STRING` and uses that fallback.

`reservation_slot_pricing_plans` is a **dbt var only** (a string environment variable cannot carry a mapping). Map `reservation_id` to a plan name. Other reservations use `slot_pricing_plan`.

```yml
vars:
  use_edition_slot_pricing: true
  slot_pricing_plan: pay_as_you_go
  reservation_slot_pricing_plans:
    "admin-project:US.etl": commitment_3_year
```

## Package

These settings are used to configure how dbt will run and materialize the models.

`jobs_with_cost` covers `lookback_window_days` of jobs. The source includes one extra day before the parent-script window, so a parent `SCRIPT` job at the edge can still pass its dbt comment to a child, and so BigQuery can prune `INFORMATION_SCHEMA.JOBS`. The audit-log input exposes `creation_time`, so the same predicate applies there.

Views that read `jobs_with_cost` directly cover that same window: `jobs_by_project_with_cost`, `query_with_better_pricing_using_on_demand_view`, `query_with_better_pricing_using_flat_pricing_view`, and `bi_engine_materialized_view_analysis`. Raise `lookback_window_days` for a longer history.

| Variable | Environment Variable | Description | Default |
|----------|-------------------|-------------|---------|
| `lookback_window_days` | `DBT_BQ_MONITORING_LOOKBACK_WINDOW_DAYS` | Monitoring window in days. `jobs_with_cost` keeps only this many days. | `7` |
| `initial_backfill_days` | `DBT_BQ_MONITORING_INITIAL_BACKFILL_DAYS` | Days of history `project_by_project_table` loads on the first build, on full refresh, and as the furthest incremental catch-up (the greater of the current max partition and this many days). Does not follow `lookback_window_days`. Integer from 1 to 166 (`166 * 24 = 3984` hourly partitions, under BigQuery's 4000-partition insert limit). `0`, negatives, values above 166, and non-integer strings fail compilation. An environment variable may be a digit string such as `"166"`. | `166` |
| `table_reference_retention_days` | `DBT_BQ_MONITORING_TABLE_REFERENCE_RETENTION_DAYS` | Requires a version after 0.28.0. Days of history kept by `table_reference_incremental`, which gives `unused_tables` its `last_used_date`. Integer greater than or equal to `lookback_window_days`; other values fail compilation. See [table usage history](#table-usage-history) before you change it | `lookback_window_days` |
| `jobs_reprocess_window_hours` | `DBT_BQ_MONITORING_JOBS_REPROCESS_WINDOW_HOURS` | Requires a version after 0.28.0. Hours before the last loaded partition that each run reads and rewrites again, to count jobs that were still running during an earlier run. Integer from `0` to `24 * lookback_window_days`; other values fail compilation. `6` is a good start. See [jobs still running during a run](#jobs-still-running-during-a-run) | `0` (off) |
| `lookback_incremental_billing_window_days` | `DBT_BQ_MONITORING_LOOKBACK_INCREMENTAL_BILLING_WINDOW_DAYS` | Days of billing export that `compute_billing_per_hour` and `storage_billing_per_hour` re-read on each incremental run, to pick up late billing rows. Only used when the [billing export](/configuration/gcp-billing) is enabled | `3` |
| `output_materialization` | `DBT_BQ_MONITORING_OUTPUT_MATERIALIZATION` | Has an effect only in versions after 0.28.0. `table` or `view`, for `dataset_with_cost`, `dbt_bigquery_monitoring_options`, `most_repeated_models` and `unused_tables` only. Other values fail compilation. See [output materialization](#output-materialization) | `table` |
| `output_limit_size` | `DBT_BQ_MONITORING_OUTPUT_LIMIT_SIZE` | Row limit (and rank cut-off) of the "top N" datamarts such as `most_expensive_jobs`, `slowest_jobs`, `most_expensive_users`, `most_expensive_tables` or `cost_by_label` | `1000` |
| `output_partition_expiration_days` | `DBT_BQ_MONITORING_TABLE_EXPIRATION_DAYS` | Partition expiration (`partition_expiration_days`) of the long-history incremental models. See [data retention](/upgrading#data-retention) for the models it applies to | `365` days |
| `use_copy_partitions` | `DBT_BQ_MONITORING_USE_COPY_PARTITIONS` | Use dbt-bigquery's `copy_partitions` option for `insert_overwrite` incremental models (partitions are replaced with copy jobs instead of a `MERGE`) | `true` |
| `google_information_schema_model_materialization` | `DBT_BQ_MONITORING_GOOGLE_INFORMATION_SCHEMA_MODELS_MATERIALIZATION` | Forces one materialization on the `INFORMATION_SCHEMA` models, in region mode and in project mode. Leave it unset to get the defaults: `ephemeral` in region mode (the 3 project-options models are views and `information_schema_partitions` uses `information_schema_batched_table`), `project_by_project_table` in project mode | unset |
| `partitions_table_batch_size` | `DBT_BQ_MONITORING_PARTITIONS_TABLE_BATCH_SIZE` | Max tables per `INFORMATION_SCHEMA.PARTITIONS` query. BigQuery rejects scans of more than 1000 tables; the package lists tables and queries oversized datasets in batches. Defaults to 900 to stay under the limit. Datasets at or below this size keep a single unfiltered `PARTITIONS` query. | `900` |

### Output materialization

Versions up to 0.28.0 accept `output_materialization` but ignore it. Later versions apply it to the four datamarts `dataset_with_cost`, `dbt_bigquery_monitoring_options`, `most_repeated_models` and `unused_tables`.

`output_materialization: view` avoids storing them, but each read then runs their query again, including the `INFORMATION_SCHEMA` scans behind it in region mode. Keep `table` when a dashboard reads them often.

On dbt Core, a normal run fails when it has to replace an existing table with a view. Switch once with a full refresh of these four models, without `+`:

```bash
dbt run --full-refresh -s dataset_with_cost dbt_bigquery_monitoring_options most_repeated_models unused_tables
```

### Table usage history

`table_reference_retention_days` requires a version after 0.28.0.

By default `table_reference_incremental` keeps `lookback_window_days` of table references, so `unused_tables.last_used_date` is `NULL` for a table last referenced before that. Set `table_reference_retention_days` to keep more. `read_heavy_tables` and `write_only_tables` still cover `lookback_window_days`.

dbt sets the partition expiration only when it creates a table. If `table_reference_incremental` already exists, changing the variable is not enough. Update the table once, and history then accumulates from that day:

```sql
ALTER TABLE `<project>.<dataset>.table_reference_incremental`
SET OPTIONS (partition_expiration_days = 90)
```

To load past days at once instead, rebuild `jobs_with_cost` and `table_reference_incremental` with a longer lookback for one command, then run the package as usual to put `jobs_with_cost` back on its normal window:

```bash
dbt run --full-refresh -s jobs_with_cost table_reference_incremental \
  --vars '{lookback_window_days: 90, table_reference_retention_days: 90}'
```

This scans 90 days of jobs, and loads only the days your job source still holds. Environment variables take precedence over `--vars`, so unset them for this command.

A later full refresh of `table_reference_incremental` without that longer lookback drops the accumulated history and reloads only `lookback_window_days`.

### Jobs still running during a run

`jobs_reprocess_window_hours` requires a version after 0.28.0.

The job tables only count finished jobs, in the hour the job was created. By default a run reads again from the last loaded hour. A job created before that hour and still running during the previous run is therefore never counted, and its cost is missing.

Set a window to read the hours before it again on each run:

```yml
vars:
  jobs_reprocess_window_hours: 6
```

A job is then counted once, with its final values, as long as it finishes within that many hours of its creation, queue time included. Pick a value above the duration of your longest usual jobs: 6 hours is a good start, as it is the [execution time limit](https://cloud.google.com/bigquery/quotas#query_jobs) of a BigQuery query.

- **It covers** the job-level, per-minute, hourly and daily tables that read jobs, `table_reference_incremental`, and in project mode the partitioned `INFORMATION_SCHEMA` tables (jobs, timelines, sessions and shared dataset usage). It does not change the tables fed by the [billing export](/configuration/gcp-billing).
- **It rewrites whole partitions.** Tables partitioned by day read again every day that the window touches. A partition that its source no longer holds in full is left as it is.
- **It does not repair the past.** Jobs missed before you turn it on, or longer than the window, stay missing.
- **It costs more.** Each run reads more job history and replaces more partitions. The more often you run the package, the more this adds up.
- **Keep it well below `lookback_window_days`.** A job that leaves the lookback before a run sees it finished cannot be counted.
- **In project mode**, the hours of the window are deleted, then loaded again project by project. If a project's query fails, or if you remove a project from `input_gcp_projects`, those hours are missing for that project.

No full refresh is needed to turn it on or off.

### Client type

`jobs_with_cost.client_type` is a STRING label. Labels, the dbt query comment, and the user agent classify Elementary, dbt, Airflow, Looker, Sheets, scheduled queries, Dataform, Hex, Fivetran, Hightouch, Rudderstack, Tableau, Metabase, Mode, Sigma, Lightdash, Prefect, Dagster, and Stitch. A dbt user agent is `dbt`. `Service account` is used only when no specific client matched. NULL labels, a NULL user agent, and a blank user agent are `Unknown`. A non-empty user agent that matches nothing is the label. `compute_rollup_per_minute` and `compute_rollup_per_hour` store the same label.

### Repeated query grouping

`jobs_costs_incremental`, `most_repeated_jobs`, and `materialization_candidates` group by `query_fingerprint`: `query_info.query_hashes.normalized_literals` when BigQuery populated it, otherwise the raw query text. A null hash does not merge different texts. `query` is one example statement for that fingerprint. `jobs_costs_incremental` is clustered by `hour` and `query`. `most_repeated_jobs` and `materialization_candidates` are views over that table. `most_repeated_jobs` sums each hour's totals once per fingerprint.

### `INFORMATION_SCHEMA.PARTITIONS` 1000-table limit

[BigQuery limits `INFORMATION_SCHEMA.PARTITIONS` to 1000 tables per query](https://docs.cloud.google.com/bigquery/docs/information-schema-partitions). `input_datasets` only chooses which datasets are scanned, so it does not help when a needed dataset itself has more than 1000 tables.

By default `information_schema_partitions` uses the `information_schema_batched_table` materialization: it counts tables in each dataset, leaves small datasets as one unfiltered `SELECT`, and queries larger datasets with `WHERE table_name IN UNNEST([...])` in separate jobs (never `UNION ALL`'d in one statement). View or ephemeral overrides (`google_information_schema_model_materialization`) cannot split those jobs and will fail if any selected dataset needs batching.

Other dataset-scanned `INFORMATION_SCHEMA` models (`KEY_COLUMN_USAGE`, `CONSTRAINT_COLUMN_USAGE`, `SEARCH_INDEXES*`) do not document this 1000-table cap, so they are unchanged.

### GCP Billing export configuration

See [GCP Billing export](/configuration/gcp-billing) for more information.

| Variable | Environment Variable | Description | Default |
|----------|-------------------|-------------|---------|
| `enable_gcp_billing_export` | `DBT_BQ_MONITORING_ENABLE_GCP_BILLING_EXPORT` | Toggle to enable GCP billing export monitoring | `false` |
| `gcp_billing_export_storage_project` | `DBT_BQ_MONITORING_GCP_BILLING_EXPORT_STORAGE_PROJECT` | The GCP project where billing export data is stored | none, required when enabled |
| `gcp_billing_export_dataset` | `DBT_BQ_MONITORING_GCP_BILLING_EXPORT_DATASET` | The dataset for GCP billing export data | none, required when enabled |
| `gcp_billing_export_table` | `DBT_BQ_MONITORING_GCP_BILLING_EXPORT_TABLE` | Exact name of the detailed usage cost export table, suffix included (`gcp_billing_export_resource_v1_<suffix>`), as it appears in the export dataset | none, required when enabled |

### GCP BigQuery Audit logs configuration

See [GCP BigQuery Audit logs](/configuration/audit-logs) for more information.

| Variable | Environment Variable | Description | Default |
|----------|-------------------|-------------|---------|
| `enable_gcp_bigquery_audit_logs` | `DBT_BQ_MONITORING_GCP_BIGQUERY_AUDIT_LOGS` | Toggle to enable GCP BigQuery Audit logs monitoring | `false` |
| `gcp_bigquery_audit_logs_storage_project` | `DBT_BQ_MONITORING_GCP_BIGQUERY_AUDIT_LOGS_STORAGE_PROJECT` | The GCP project where BigQuery Audit logs data is stored | none, required when enabled |
| `gcp_bigquery_audit_logs_dataset` | `DBT_BQ_MONITORING_GCP_BIGQUERY_AUDIT_LOGS_DATASET` | The dataset for BigQuery Audit logs data | none, required when enabled |
| `gcp_bigquery_audit_logs_table` | `DBT_BQ_MONITORING_GCP_BIGQUERY_AUDIT_LOGS_TABLE` | The table for BigQuery Audit logs data. See [audit logs configuration](/configuration/audit-logs) for details on which table to use | `cloudaudit_googleapis_com_data_access` |
| `should_combine_audit_logs_and_information_schema` | `DBT_BQ_MONITORING_SHOULD_COMBINE_AUDIT_LOGS_AND_INFORMATION_SCHEMA` | When audit logs are enabled, enrich the audit log jobs with the matching `INFORMATION_SCHEMA.JOBS` rows. Jobs that are only in `INFORMATION_SCHEMA.JOBS` are not included. See [Audit logs vs Information Schema](/audit-logs-vs-information-schema) | `false` |

### Experimental / Preview fields

BigQuery periodically introduces new fields in `INFORMATION_SCHEMA` views that are initially in "Preview" or "Experimental" and might not be available in all regions. The package's own `dbt_project.yml` turns them on (`true`), so they are selected by default. If one of them is not available in your region, set the matching variable to `false` (or `enable_experimental_fields: false` together with the specific variables).

`total_services_sku_slot_ms` is selected by default. It is NULL unless the job has external service costs billed with method `SERVICES_SKU`. On a normal warehouse workload the column is empty, and keeping one nullable integer costs essentially nothing. Omit it with `enable_total_services_sku_slot_ms: false` or `DBT_BQ_MONITORING_ENABLE_TOTAL_SERVICES_SKU_SLOT_MS=false`. If that variable is unset, it still follows `enable_experimental_fields`. The package sets the specific variable to `true`, so turning experimental fields off does not drop this column unless you also unset the specific variable or set it to `false`.

| Variable | Environment Variable | Description | Default |
|----------|-------------------|-------------|---------|
| `enable_experimental_fields` | `DBT_BQ_MONITORING_ENABLE_EXPERIMENTAL_FIELDS` | Toggle to enable all experimental/preview fields | `true` |
| `enable_principal_subject` | `DBT_BQ_MONITORING_ENABLE_PRINCIPAL_SUBJECT` | Toggle to enable `principal_subject` field in jobs and sessions views | `true` |
| `enable_reservation_group_path` | `DBT_BQ_MONITORING_ENABLE_RESERVATION_GROUP_PATH` | Toggle to enable `reservation_group_path` field in reservations views | `true` |
| `enable_total_services_sku_slot_ms` | `DBT_BQ_MONITORING_ENABLE_TOTAL_SERVICES_SKU_SLOT_MS` | Select `total_services_sku_slot_ms` on jobs views. The value is NULL unless the job has `SERVICES_SKU` external service costs, and keeping the nullable integer costs essentially nothing. Set this to `false`, or `DBT_BQ_MONITORING_ENABLE_TOTAL_SERVICES_SKU_SLOT_MS=false`, to omit it. When the variable is unset, `enable_experimental_fields` still controls it. | `true` |
| `enable_materialized_view_statistics` | `DBT_BQ_MONITORING_ENABLE_MATERIALIZED_VIEW_STATISTICS` | Toggle to enable `materialized_view_statistics` field in jobs views | `true` |
