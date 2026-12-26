---
sidebar_position: 7
slug: /using-the-package
---

# Using the package

If you haven't finished setting up yet, start with the [configuration guide](/configuration) first.

## Monitoring models (Datamarts)

> **💡 Want example queries?** Check out the [Monitoring Datamarts](/datamarts) guide for detailed examples and SQL recipes.

The package provides high-level datamarts designed to be easily consumed by BI tools (like Looker, Superset, Tableau) or for ad-hoc analysis. They are grouped by domain:

### 🌍 Global Overview

High-level metrics for executives and managers.

*   `global.daily_spend`: Daily cost per category. Compute is always included (from the billing export when enabled, else estimated); storage only with the [billing export](/configuration/gcp-billing).
*   `global.dbt_bigquery_monitoring_options`: Current configuration of the package.

### ⚡ Compute Analysis

Analyze query costs, performance, and user behavior.

#### Costs & Pricing
*   `compute.time.compute_cost_per_hour_view`: Detailed hourly breakdown of compute costs.
*   `compute.time.compute_cost_per_minute_view`: Finer granularity for spotting cost spikes.
*   `compute.jobs.query_with_better_pricing_using_flat_pricing_view`: Identifies queries that would be cheaper under a flat-rate (slot-based) model.
*   `compute.jobs.query_with_better_pricing_using_on_demand_view`: Identifies queries that would be cheaper under on-demand pricing.

#### Performance & Top Consumers
*   `compute.jobs.most_expensive_jobs`: The top queries driving your bill.
*   `compute.jobs.most_repeated_jobs`: Identifies queries running too frequently. Grouped by normalized query hash, with the raw query text when that hash is null.
*   `compute.jobs.slowest_jobs`: Queries with the longest duration (latency analysis).
*   `compute.jobs.job_performance_insights`: Per-job slot contention, shuffle quota, partition skew, high-cardinality joins, and shuffle spill. `job_performance_insights_per_hour` is the hourly rollup.
*   `compute.users.most_expensive_users`: Which users or service accounts spend the most?
*   `compute.models.most_expensive_models`: (Requires Query Comments) Which dbt models are the most expensive to run?

#### BI Engine
*   `compute.bi_engine.bi_engine_materialized_view_analysis`: BI Engine usage and materialized view effectiveness per project, over the lookback window.

### 💾 Storage Analysis

Monitor storage growth, costs, and optimization opportunities.

#### Costs & Optimization
*   `storage.storage_billing_per_hour`: Hourly storage costs from the [billing export](/configuration/gcp-billing) (only when it is enabled).
*   `storage.dataset_with_cost`: Aggregated cost by dataset.
*   `storage.most_expensive_tables`: Top tables by storage cost.
*   `storage.unused_tables`: Every table with its last-used date within the kept job history (a null date means no query referenced it in that window).
*   `storage.read_heavy_tables`: Tables with high read/write ratios.

#### Billing Models
*   `storage.table_with_potential_savings`: Tables where the other storage billing model (logical or physical) would be cheaper.
*   `storage.dataset_with_potential_savings`: The same comparison per dataset.

---

## Google INFORMATION_SCHEMA tables

The package exposes Google's `INFORMATION_SCHEMA` views as standard dbt models. This allows you to query metadata across multiple projects seamlessly.

> **Note**: In region mode these models are `ephemeral` (reference them with `ref()`), except the 3 project-options views and `information_schema_partitions`, a table so that datasets with more than 1000 tables can be queried in batches. In project mode they are tables loaded project by project. See [architecture](/architecture#materialization-strategy).

### Usage Example

```sql
SELECT query, total_bytes_billed
FROM {{ ref('information_schema_jobs') }}
WHERE creation_time > TIMESTAMP_SUB(CURRENT_TIMESTAMP(), INTERVAL 1 HOUR)
ORDER BY total_bytes_billed DESC
LIMIT 10
```

### Available Models Reference

(Prefix all refs with `information_schema_`)

**Jobs & Performance**
*   `jobs`, `jobs_by_project`, `jobs_by_user` (`jobs_by_folder` and `jobs_by_organization` are disabled by default)
*   `jobs_by_project` is enabled. In project mode it repeats the `jobs` scan because BigQuery treats `JOBS` and `JOBS_BY_PROJECT` as the same view. Set `+enabled: false` on `information_schema_jobs_by_project` in your root `dbt_project.yml` if you do not query it.
*   `jobs_timeline` (visualize concurrency)

**Storage & Tables**
*   `tables`, `table_storage`, `table_snapshots`
*   `columns`, `column_field_paths` (schema details)
*   `partitions`
*   `property_graphs` (property graph metadata)

**Access & Security**
*   `object_privileges` (who can see what)
*   `row_access_policies` (row-level security policies and their filters; disabled by default because it needs [more rights](/required-rights))
*   `search_indexes`, `vector_indexes`
*   `ai_indexes`, `ai_index_columns` (preview, disabled by default)
*   `search_index_storage_usage_timeline_by_folder` (daily billable storage of search indexes; preview, disabled by default)

**Configuration & Reservations**
*   `reservations`, `assignments` (slots management)
*   `reservations_timeline` (capacity over time)
*   `failover_history` (managed disaster-recovery failovers; preview, disabled by default)
*   `bi_capacities` (BI Engine)
*   `project_options`, `effective_project_options`, `project_options_changes` (views in region mode)

### Models disabled by default

These models are built only if you enable them:

| Models | Why they are off |
|---|---|
| `row_access_policies` | Needs [more rights](/required-rights) |
| `ai_indexes`, `ai_index_columns`, `search_index_storage_usage_timeline_by_folder`, `failover_history` | Preview views |
| `*_by_folder` (jobs, jobs_timeline, streaming_timeline, write_api_timeline, table_storage, table_storage_usage_timeline) | Need folder-level rights. Tag `dbt-bigquery-monitoring-information-schema-by-folder` |
| `*_by_organization` (jobs, jobs_timeline, streaming_timeline, write_api_timeline, table_storage, table_storage_usage_timeline, search_indexes, recommendations) | Need a Google Cloud organization and organization-level rights. Tag `dbt-bigquery-monitoring-information-schema-by-organization` |

Enable one from your root `dbt_project.yml`, under the model's folder in `models/information_schema/`, with a literal boolean:

```yaml
models:
  dbt_bigquery_monitoring:
    information_schema:
      access_control:
        information_schema_row_access_policies:
          +enabled: true
      jobs:
        information_schema_jobs_by_organization:
          +enabled: true
```

...and many more mapping to the official [BigQuery Information Schema](https://cloud.google.com/bigquery/docs/information-schema-intro).
