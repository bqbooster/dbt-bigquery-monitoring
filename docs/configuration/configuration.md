---
sidebar_position: 5
slug: /configuration
---

# Configuration

Settings have default values that can be overridden using:

- **dbt project variables** (defined in `dbt_project.yml` or passed via CLI `--vars`)
- **Environment variables** (prefixed with `DBT_BQ_MONITORING_`)

Environment variables always take priority over dbt variables, which take priority over defaults.

:::tip

To get the best out of this package, configure all relevant data sources:

1. Pick the right **[mode](#modes)** for your GCP setup (region vs. project)
2. **[Add metadata to queries](#add-metadata-to-queries-recommended)** so dbt model names show up in job costs
3. Enable **[GCP BigQuery audit logs](/configuration/audit-logs)** for richer job history
4. Enable **[GCP Billing export](/configuration/gcp-billing)** for exact dollar costs
5. Tune **[package settings](/configuration/package-settings)** (pricing, look-back window, etc.)

:::

## How to choose your setup

```mermaid
flowchart TD
    A[Start] --> B{Single GCP project\nand same execution\n+ storage project?}
    B -->|Yes| C[Region mode\nbq_region]
    B -->|No| D[Project mode\ninput_gcp_projects]
    C --> E{Want richer\njob history?}
    D --> E
    E -->|Yes| F[Enable audit logs\nenable_gcp_bigquery_audit_logs]
    E -->|No| G{Want exact\ndollar costs?}
    F --> G
    G -->|Yes| H[Enable billing export\nenable_gcp_billing_export]
    G -->|No| I[Done ✅]
    H --> I

    style C fill:#d4edda,stroke:#28a745
    style D fill:#d4edda,stroke:#28a745
    style F fill:#d1ecf1,stroke:#17a2b8
    style H fill:#d1ecf1,stroke:#17a2b8
    style I fill:#cce5ff,stroke:#004085
```

---

## Modes

The package has two base modes that control how it reads from `INFORMATION_SCHEMA`.

:::note

The default region is `us`. There is no cross-region querying in BigQuery, so use
one dbt project per region and optionally
[replicate tables to a central region](https://cloud.google.com/bigquery/docs/data-replication)
for an aggregated view.

To find a job's region: open **Job history** in the BQ UI → click a job → look at the **Location** field.

:::

### Region mode (default)

The package reads the `region-<bq_region>.INFORMATION_SCHEMA` views of the project that runs the dbt
queries: `execution_project` in your dbt profile, or `project` when it is not set.
This is the simplest setup.

Most `INFORMATION_SCHEMA` models are **ephemeral**: reference them from your own models with `ref()`.
The three project-options models are views, and `information_schema_partitions` is a table
(see [the 1000-table limit](/configuration/package-settings#information_schemapartitions-1000-table-limit)).

**When to use:** you monitor the project that runs dbt, in one region.

```yml
# dbt_project.yml
vars:
  bq_region: 'us'          # US multi-region (default)
  # bq_region: 'EU'        # EU multi-region
  # bq_region: 'europe-west1'  # specific region
```

The execution project can differ from the project that stores the models. Region mode still monitors the
execution project only: to monitor the storage project or any other one, use [project mode](#project-mode).

:::note

Up to version 0.28.0, region mode failed on its views when both projects differed:

```
Within a standard SQL view, references to tables/views require explicit project IDs
unless the entity is created in the same project that is issuing the query
```

Later versions name the execution project in the SQL. On an older version, use **project mode**.

:::

### Project mode

Monitor specific GCP projects by listing them explicitly. All `INFORMATION_SCHEMA` tables are
materialized into consolidated BigQuery tables via the `project_by_project_table` custom materialization.

**When to use:** multiple GCP projects, or when your dbt execution project is different from the monitored projects.

```yml
# dbt_project.yml
vars:
  input_gcp_projects:
    - 'my-production-project'
    - 'my-analytics-project'
    - 'my-platform-project'
```

#### Supported input formats for `input_gcp_projects`

You can pass projects in multiple ways — all are normalized internally to a list of strings.

**In `dbt_project.yml`:**

```yml
vars:
  input_gcp_projects: 'single-project'          # single project as string
```

```yml
vars:
  input_gcp_projects: ['project-a', 'project-b']  # multiple projects as list
```

**From the CLI:**

```bash
# Single project
dbt run --vars '{"input_gcp_projects": "my-project"}'

# Multiple projects
dbt run --vars '{"input_gcp_projects": ["project-a", "project-b"]}'
```

**As environment variables:**

```bash
# Single project
export DBT_BQ_MONITORING_GCP_PROJECTS="my-project"

# Multiple projects (with or without quotes around values)
export DBT_BQ_MONITORING_GCP_PROJECTS='["project-a","project-b"]'
export DBT_BQ_MONITORING_GCP_PROJECTS='[project-a,project-b]'

# Empty (region mode will be used as fallback)
export DBT_BQ_MONITORING_GCP_PROJECTS='[]'
```

:::warning

In project mode, the package creates **intermediate materialized tables** per project to avoid
BigQuery limits when querying too many projects simultaneously. This is handled automatically
via the `project_by_project_table` custom materialization in the `macros` folder.
The first build, a full refresh, and the incremental catch-up floor load `initial_backfill_days`
of history (default 166, the hourly partition-insert cap). It does not follow `lookback_window_days`.
Lower it when the first scan should be shorter. That also shortens how far a later incremental run
reaches back. Keep it greater than or equal to `lookback_window_days` so a later increase in the
monitoring window still has history in the consolidated tables. Values outside 1–166, and
non-integer strings, fail compilation.
`information_schema_jobs_by_project` is enabled. `INFORMATION_SCHEMA.JOBS` and
`INFORMATION_SCHEMA.JOBS_BY_PROJECT` return the same rows in project mode, so building
both repeats the jobs scan. Disable the by-project model in the root project if you
do not query it.

These extra tables need to be refreshed regularly — include them in your scheduled runs.

:::

Skip `information_schema_jobs_by_project` with a literal boolean. A Jinja expression or
`var()` in `+enabled` does not disable the model in dbt Fusion.

```yml
models:
  dbt_bigquery_monitoring:
    information_schema:
      jobs:
        information_schema_jobs_by_project:
          +enabled: false
```

### Limit dataset discovery with `input_datasets`

Use `input_datasets` when dataset-scanned `INFORMATION_SCHEMA` models
only need a known subset of `project.dataset` values. This is useful in
large environments where scanning every dataset in a region adds
unnecessary work. If you leave `input_datasets` unset, the package keeps
the default behavior and auto-discovers datasets from
`INFORMATION_SCHEMA.SCHEMATA`.

Set `input_datasets` in `dbt_project.yml` as a single string or a list.
Each entry must use the `project.dataset` format.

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

---

## Add metadata to queries (Recommended)

Tag every BigQuery job with dbt model metadata (model name, package, node ID). This enables
the `most_expensive_models` datamart and lets you trace costs back to specific dbt models.

Add the following to `dbt_project.yml`:

```yaml
query-comment:
  comment: '{{ dbt_bigquery_monitoring.get_query_comment(node) }}'
  job-label: true   # Promotes the JSON comment to BigQuery job labels
```

Once set, every query run by dbt will carry a structured comment like:

```json
{
  "app": "dbt",
  "dbt_bigquery_monitoring_version": "0.28.0",
  "dbt_version": "1.10.0",
  "project_name": "my_project",
  "target_name": "prod",
  "invocation_id": "…",
  "node_name": "my_model",
  "node_id": "model.my_project.my_model",
  "node_resource_type": "model",
  "materialized": "table",
  "…": "…"
}
```

The full list of keys is in [`macros/set_query_comment.sql`](https://github.com/bqbooster/dbt-bigquery-monitoring/blob/main/macros/set_query_comment.sql).

See the [dbt query-comment documentation](https://docs.getdbt.com/reference/project-configs/query-comment) for more options.

---

## Configuration matrix

Use this table to determine which variables are required vs. optional for each scenario.

| Scenario | Required variables | Optional variables | Guide |
|---|---|---|---|
| **Region mode** (default) | `bq_region` | `input_datasets`, `partitions_table_batch_size`, `output_partition_expiration_days`, `use_flat_pricing`, `per_billed_tb_price` | [Package settings](/configuration/package-settings) |
| **Project mode** | `input_gcp_projects` | `input_datasets`, `partitions_table_batch_size`, `bq_region`, `output_partition_expiration_days`, `use_flat_pricing` | [Package settings](/configuration/package-settings) |
| **Audit logs** | `enable_gcp_bigquery_audit_logs`, `gcp_bigquery_audit_logs_storage_project`, `gcp_bigquery_audit_logs_dataset`, `gcp_bigquery_audit_logs_table` | `should_combine_audit_logs_and_information_schema`, `google_information_schema_model_materialization` | [Audit logs](/configuration/audit-logs) |
| **Billing export** | `enable_gcp_billing_export`, `gcp_billing_export_storage_project`, `gcp_billing_export_dataset`, `gcp_billing_export_table` | `lookback_incremental_billing_window_days` | [GCP billing export](/configuration/gcp-billing) |
| **Query metadata** | `query-comment.comment` + `query-comment.job-label` in `dbt_project.yml` | — | [Query comments](https://docs.getdbt.com/reference/project-configs/query-comment) |

---

## Troubleshooting

### Debug all resolved variable values

Run this command to log every variable with its resolved value and source (env var, dbt var, or default):

```bash
dbt run-operation debug_dbt_bigquery_monitoring_variables
```

### Variable priority order

Variables are resolved in this order (first match wins):

1. **Environment variables** (`DBT_BQ_MONITORING_*`)
2. **dbt CLI variables** (`dbt run --vars '{...}'`)
3. **`dbt_project.yml` variables** (`vars:` section)
4. **Package defaults**

### Common errors

| Error | Likely cause | Fix |
|---|---|---|
| `references to tables/views require explicit project IDs` | Region mode up to version 0.28.0, with an `execution_project` that differs from `project` in the dbt profile | Upgrade the package, or use project mode with `input_gcp_projects` |
| Model produces no rows | `bq_region` doesn't match your data location | Check region with Job History → Location |
| `placeholder` in variable value | Required variable not set | Set the variable in `dbt_project.yml` or via env var |
| `Access Denied` / `Permission denied` on an `INFORMATION_SCHEMA` view in project mode | In project mode every enabled `INFORMATION_SCHEMA` model is built for each project, so dbt needs the permission of each view | Grant the permission listed in [required rights](/required-rights#permissions-per-view), or disable the model with `+enabled: false` if no datamart uses it |
| `Not found: Table <project>:<dataset>.cloudaudit_googleapis_com_data_access` | The log sink writes date-sharded tables (`..._YYYYMMDD`) | Recreate the sink with partitioned tables, see [audit logs](/configuration/audit-logs#step-1--set-up-a-log-sink-in-gcp) |
| `Not found: Table` on the billing export | `gcp_billing_export_table` is missing the billing account suffix | Use the full table name, such as `gcp_billing_export_resource_v1_XXXXXX_XXXXXX_XXXXXX` |
| `INFORMATION_SCHEMA.PARTITIONS query attempted to read too many tables` | A dataset has more than 1000 tables | Keep the default `information_schema_batched_table` materialization (unset `google_information_schema_model_materialization` for this path). Optionally lower `partitions_table_batch_size` (max 1000). `input_datasets` cannot work around a single oversized dataset |
