---
sidebar_position: 6
slug: /running-the-package
---

# Running the package

Make sure you've completed [configuration](/configuration) before scheduling jobs.

## Region mode vs project mode

The scheduling requirements differ between modes:

```mermaid
flowchart TD
    A{Which mode?}
    A -->|Region mode| B["Most INFORMATION_SCHEMA models are ephemeral:\nthey are read when downstream models run"]
    A -->|Project mode| C["INFORMATION_SCHEMA models are tables\nloaded project by project"]
    B --> F["Schedule the monitoring models\ndbt run -s +tag:dbt-bigquery-monitoring-datamarts"]
    C --> F

    style F fill:#d4edda,stroke:#28a745
```

**Region mode:** most INFORMATION_SCHEMA models are ephemeral, so there is nothing to refresh for them on their own. A few are views (`project_options`, `effective_project_options`, `project_options_changes`) and `information_schema_partitions` is a table. The monitoring models (base, intermediate and datamarts) still need regular runs.

**Project mode:** INFORMATION_SCHEMA models are materialized as `project_by_project_table`: one table that the package fills with one query per project. Partitioned ones (jobs, timelines) reload from the last loaded hour, or from `jobs_reprocess_window_hours` before it when that is set; the others are truncated and reloaded on each run. Schedule them with the monitoring models; `+tag:dbt-bigquery-monitoring-datamarts` already includes them as upstream dependencies.

See [Architecture](/architecture#materialization-strategy) for the details.

---

## Scheduling cadence

The intermediate models are incremental: each run re-reads only the most recent partitions and replaces them.

- **Run at least once every `lookback_window_days` days** (7 by default). `jobs_with_cost` only reads that window, so a longer gap leaves a hole in the job-level and hourly tables that a later run does not fill.
- Data is partitioned by hour, so an hourly or daily run both work. Choose the cadence from how fresh you need the data to be: every run executes the package queries again, so more frequent runs cost more.
- **Jobs still running during a run** are not counted later by default if they were created before the last loaded hour. Set [`jobs_reprocess_window_hours`](/configuration/package-settings#jobs-still-running-during-a-run) (versions after 0.28.0) to read the previous hours again on each run.
- With the billing export, `compute_billing_per_hour` and `storage_billing_per_hour` re-read the last `lookback_incremental_billing_window_days` days (3 by default) on each run.

Before you upgrade the package or run `--full-refresh`, read [Upgrading](/upgrading): some tables cannot be rebuilt from their sources once their history is gone.

---

## Scheduling commands

Pick the command that matches your use case:

### All monitoring models (recommended for most users)

```bash
# Run all monitoring models and their upstream dependencies
dbt run -s +tag:dbt-bigquery-monitoring-datamarts
```

### INFORMATION_SCHEMA tables only (project mode)

```bash
# Refresh the consolidated INFORMATION_SCHEMA tables
dbt run -s +tag:dbt-bigquery-monitoring-information-schema
```

### Compute models only

```bash
# Run compute models and their upstream dependencies
dbt run -s +tag:dbt-bigquery-monitoring-compute
```

### Storage models only

```bash
# Run storage models and their upstream dependencies
dbt run -s +tag:dbt-bigquery-monitoring-storage
```

### Everything

```bash
# Run all package models
dbt run -s +tag:dbt-bigquery-monitoring
```

:::tip

Always use the `+` prefix (e.g. `+tag:dbt-bigquery-monitoring-datamarts`) to include upstream
dependencies. Without it, base models may not be up to date.

:::

---

## Available tags

| Tag | What it selects |
|---|---|
| `dbt-bigquery-monitoring` | All models in the package |
| `dbt-bigquery-monitoring-information-schema` | INFORMATION_SCHEMA wrapper models |
| `dbt-bigquery-monitoring-datamarts` | Every model under `models/monitoring`: base, intermediate and datamart models |
| `dbt-bigquery-monitoring-compute` | Compute models under `models/monitoring/compute` (intermediate and datamarts) |
| `dbt-bigquery-monitoring-storage` | Storage models under `models/monitoring/storage` (intermediate and datamarts) |
| `dbt-bigquery-monitoring-information-schema-by-folder` | Folder-level INFORMATION_SCHEMA models, [disabled by default](/using-the-package#models-disabled-by-default) |
| `dbt-bigquery-monitoring-information-schema-by-organization` | Organization-level INFORMATION_SCHEMA models, [disabled by default](/using-the-package#models-disabled-by-default) |

---

## CI environments

:::warning

This package requires broad INFORMATION_SCHEMA access that is typically not available
in CI environments. **Exclude it from CI runs** to avoid failures:

```bash
# In CI — exclude all package models
dbt run --exclude tag:dbt-bigquery-monitoring
```

You can put the same exclusion in a [selector](https://docs.getdbt.com/reference/node-selection/yaml-selectors) used by your CI job.

Run the package only in your **production** or **staging** dbt environment.

:::

---

Read more about the available models in [using the package](/using-the-package).
