---
sidebar_position: 6.5
slug: /upgrading
---

# Upgrading

## Upgrade steps

1. Read the release notes in the [changelog](https://github.com/bqbooster/dbt-bigquery-monitoring/blob/main/CHANGELOG.md) for every version between yours and the target. They say when a release needs a full refresh, a new variable or a new permission.
2. Update the version range in `packages.yml` and run `dbt deps`.
3. Check the resolved settings: `dbt run-operation debug_dbt_bigquery_monitoring_variables`.
4. Run the package as usual. Use `--full-refresh` only on the models the release notes name, and check the table below first.

## Full refresh safety

A full refresh rebuilds a table from its sources. Some sources keep less history than the table itself, so the rebuild drops the older rows.

| Model | Rebuilt from | Full refresh |
|---|---|---|
| `compute_cost_per_minute` | `compute_rollup_per_minute` (no time filter) | Fails once the source holds more than 4,000 hours of activity, about 166 days (see [below](#hourly-partition-limit)). Safe under that |
| `compute_rollup_per_hour`, `compute_cost_per_hour` | their per-minute tables (no time filter) | Safe |
| `reservation_usage_per_hour` | `reservation_usage_per_minute` (no time filter) | Safe |
| `compute_billing_per_hour`, `storage_billing_per_hour` | the billing export | Safe, as long as the export still holds the history |
| `jobs_costs_incremental`, `users_costs_incremental`, `models_costs_incremental`, `job_performance_insights`, `job_performance_insights_per_hour` | `jobs_with_cost` (last `lookback_window_days`) | Nothing to lose: these tables only keep `lookback_window_days` |
| `table_reference_incremental` | `jobs_with_cost` (last `lookback_window_days`) | Nothing to lose by default. With a longer [`table_reference_retention_days`](/configuration/package-settings#table-usage-history) (versions after 0.28.0), loses everything older than `lookback_window_days` |
| `compute_rollup_per_minute` | `jobs_with_cost` (last `lookback_window_days`) | Loses everything older than `lookback_window_days` |
| `reservation_usage_per_minute` | `compute_cost_per_minute` (last `lookback_window_days`) | Loses everything older than `lookback_window_days` |
| `daily_spend` | hourly tables (kept `output_partition_expiration_days`) | Loses days older than the hourly tables' retention. It has no partition expiration, so it can hold more history than they do |

### Hourly partition limit

BigQuery rejects a query that writes [more than 4,000 partitions](https://cloud.google.com/bigquery/quotas#partitioned_tables). `compute_cost_per_minute` has one partition per hour and keeps `output_partition_expiration_days` (365 by default, up to 8,760 partitions). A full refresh writes them all in one query, so it fails when `compute_rollup_per_minute` holds more than that:

```
Too many partitions produced by query, allowed 4000, query produces at least ... partitions
```

- **The table is usually kept.** dbt replaces it in one statement, and a failed statement changes nothing. The models built after it are skipped in that run, and the next normal run works as before.
- **The table is lost if its partitioning or clustering changed.** dbt then drops it before the query that fails. Its costs up to the hour of the last run are still in `compute_cost_per_hour`, but not per minute, and later runs fail too, because they have to create the table again.
- **The package has no option to rebuild it in several parts.** Leave this table out of full refreshes when it holds more than 166 days. Normal runs only write the latest hours and are not affected.

The other tables with one partition per hour (`compute_rollup_per_minute`, `reservation_usage_per_minute` and the tables that only keep `lookback_window_days`) reload `lookback_window_days`, so they reach the limit only when that variable is above 166. The tables per hour and `daily_spend` have one partition per day.

### Cascading refreshes

Full refreshes cascade: once `compute_rollup_per_minute` has been fully refreshed, a full refresh of `compute_cost_per_minute` or of the hourly tables only gets the days left in it.

:::tip

To keep history, refresh only the models that need it, for example
`dbt run -s compute_rollup_per_hour --full-refresh`, and avoid `dbt run --full-refresh` on the whole package.
A BigQuery [table snapshot](https://cloud.google.com/bigquery/docs/table-snapshots-intro) or copy taken before the run is a simple way to keep a fallback.

:::

## Data retention

Retention is set by partition expiration on the intermediate tables:

| Retention | Models |
|---|---|
| `output_partition_expiration_days` (365 days by default) | `compute_rollup_per_minute`, `compute_rollup_per_hour`, `compute_cost_per_minute`, `compute_cost_per_hour`, `compute_billing_per_hour`, `storage_billing_per_hour`, `reservation_usage_per_minute`, `reservation_usage_per_hour` |
| `lookback_window_days` (7 days by default) | `jobs_costs_incremental` (and the job datamarts built on it, such as `most_expensive_jobs` and `slowest_jobs`), `users_costs_incremental`, `models_costs_incremental`, `job_performance_insights`, `job_performance_insights_per_hour`, and `table_reference_incremental` unless `table_reference_retention_days` is set (versions after 0.28.0) |
| None | `daily_spend` |
| 180 days | The `information_schema_jobs*`, `information_schema_jobs_timeline*`, `information_schema_sessions*` and `information_schema_shared_dataset_usage` models, when they are materialized as tables (project mode). In region mode they are ephemeral and keep nothing |

dbt applies partition expiration when it creates a table. After you change one of these variables, check the partition expiration of the existing tables in BigQuery, and update it there or full-refresh the model (check the table above first).

## Known limits

- **`INFORMATION_SCHEMA.JOBS` history:** Google keeps a limited job history, about 6 months (see the [JOBS view](https://cloud.google.com/bigquery/docs/information-schema-jobs) documentation). Use [audit logs](/configuration/audit-logs) for longer history.
- **Region mode covers one project:** it reads `region-<bq_region>.INFORMATION_SCHEMA` of the project that runs dbt. Use [project mode](/configuration#project-mode) to monitor other projects.
- **One region per run:** every INFORMATION_SCHEMA query uses `bq_region`. Projects with data in several regions need one run per region.
- **Lookback window:** job-level datamarts only cover `lookback_window_days`. A gap between runs longer than that window leaves a hole in the hourly tables (see [scheduling cadence](/running-the-package#scheduling-cadence)).
- **`INFORMATION_SCHEMA.PARTITIONS`:** Google limits the number of tables a query on it can read. The package batches that model; see [package settings](/configuration/package-settings#information_schemapartitions-1000-table-limit).
- **Combined audit logs mode:** jobs that are only in `INFORMATION_SCHEMA.JOBS` are not included (see [Audit logs vs Information Schema](/audit-logs-vs-information-schema)).
- **Estimated costs:** without the [billing export](/configuration/gcp-billing), costs come from the prices set in [package settings](/configuration/package-settings). They do not account for discounts or free tiers.
- **Costs stored by versions up to 0.28.0 are slightly low:** each job was rounded to the cent before the sum, so jobs under half a cent counted for 0. Later versions store exact sums, but only in the partitions they write: a small step appears at the upgrade date in the compute costs per minute, per hour and in `daily_spend` (without the billing export). A full refresh is not a way to correct the history: `compute_rollup_per_minute` and `daily_spend` would lose it (see [Full refresh safety](#full-refresh-safety)).
