---
sidebar_position: 2
slug: /architecture
---

# Architecture

`dbt-bigquery-monitoring` is a dbt package that ingests raw BigQuery metadata from multiple
GCP sources and transforms it into business-ready monitoring tables.

## Data flow

```mermaid
flowchart LR
    subgraph GCP["Google Cloud (sources)"]
        IS["INFORMATION_SCHEMA\n(JOBS, TABLE_STORAGE, RESERVATIONS…)"]
        CA["Cloud Audit Logs sink\n(cloudaudit_googleapis_com_data_access)"]
        CB["Cloud Billing export\n(gcp_billing_export_resource_v1_…)"]
    end

    subgraph PKG["dbt-bigquery-monitoring"]
        subgraph isw["INFORMATION_SCHEMA models"]
            ISM["information_schema_*"]
        end

        subgraph base["Base layer"]
            BAL["bigquery_audit_logs_v2\n→ jobs_from_audit_logs"]
            BEX["gcp_billing_export_resource_v1"]
            JWC["jobs_with_cost"]
            SWC["storage_with_cost"]
        end

        subgraph intermediate["Intermediate layer (incremental tables)"]
            INT["compute_rollup_per_minute\njobs_costs_incremental\ncompute_billing_per_hour\n…"]
        end

        subgraph datamarts["Datamarts (output)"]
            DM["most_expensive_jobs\nmost_expensive_users\ndaily_spend\nunused_tables\n…"]
        end
    end

    IS --> ISM
    ISM --> JWC
    ISM --> SWC
    CA --> BAL
    BAL --> JWC
    CB --> BEX
    BEX --> INT

    JWC --> INT
    INT --> DM
    SWC --> DM

    classDef google fill:#f9d1c3,stroke:#e88366,color:#333
    classDef base fill:#c3e2f9,stroke:#66a9e8,color:#333
    classDef intermediate fill:#fff3cd,stroke:#ffc107,color:#333
    classDef datamarts fill:#d4edda,stroke:#28a745,color:#333

    class IS,CA,CB google
    class ISM,BAL,BEX,JWC,SWC base
    class INT intermediate
    class DM datamarts
```

---

## Layer descriptions

### INFORMATION_SCHEMA models

One model per [BigQuery `INFORMATION_SCHEMA` view](https://cloud.google.com/bigquery/docs/information-schema-intro),
named `information_schema_<view>`. In region mode they read `region-<bq_region>.INFORMATION_SCHEMA`
of the execution project. In **project mode**, `INFORMATION_SCHEMA` cannot be queried across projects
in a single BigQuery job, so each model is a table filled project by project with the
`project_by_project_table` custom materialization.

### Base layer

Raw data ingestion and standardization (`models/monitoring/base`):

| Model | Source | Description |
|---|---|---|
| `bigquery_audit_logs_v2`, `bigquery_audit_logs` | Cloud Audit Logs | Audit log events of the sink table (only when audit logs are enabled) |
| `jobs_from_audit_logs` | ↑ | Job records rebuilt from the audit log events |
| `gcp_billing_export_resource_v1` | Cloud Billing export | Detailed SKU-level billing records (only when the billing export is enabled) |
| `jobs_with_cost` | INFORMATION_SCHEMA and/or audit logs | **Central model**: one row per job over `lookback_window_days`, with its cost |
| `storage_with_cost` | INFORMATION_SCHEMA | Table storage metrics with storage cost and billing-model savings |
| `table_and_storage_with_cost` | INFORMATION_SCHEMA | `storage_with_cost` joined with table metadata |

### Intermediate layer

Incremental tables (`models/monitoring/*/intermediate`) that keep history beyond the
`lookback_window_days` window of `jobs_with_cost`: per-minute and per-hour rollups, costs,
reservation usage, billing and per-job tables. Their retention is listed in
[data retention](/upgrading#data-retention).

`job_performance_insights` is an incremental table in this layer. It reads `jobs_with_cost` for the lookback window (only performance-insight leaves and shuffle byte fields). `job_performance_insights_per_hour` aggregates that table and does not scan `INFORMATION_SCHEMA` again.

### Datamarts

High-level, business-ready outputs designed for direct BI tool consumption or ad-hoc queries.
Most are views over the intermediate tables.
See [Using the package](/using-the-package) and [Monitoring Datamarts](/datamarts) for details.

---

## Materialization strategy

| Layer | Region mode | Project mode |
|---|---|---|
| INFORMATION_SCHEMA models | `ephemeral`; the 3 project-options models are `view`; `information_schema_partitions` uses `information_schema_batched_table` | `project_by_project_table`: one table loaded project by project. Partitioned models (jobs, timelines…) add rows from the last loaded hour; the others are truncated and reloaded on each run |
| Base models | `ephemeral` for the audit log and billing sources; `view` for `jobs_with_cost`, `storage_with_cost`, `table_and_storage_with_cost`, `jobs_from_audit_logs` | same |
| `jobs_with_cost` | `view` over `lookback_window_days` of jobs; the source scan includes one extra day | same |
| Intermediate | `incremental` (`insert_overwrite`, partitioned by hour or day) | same |
| Datamarts | mostly `view`; `daily_spend` is `incremental`; `dbt_bigquery_monitoring_options`, `dataset_with_cost`, `unused_tables` and `most_repeated_models` are `table` by default | same |

Setting `google_information_schema_model_materialization` forces one materialization on the
`INFORMATION_SCHEMA` models in both modes (see [package settings](/configuration/package-settings)).

From the first version after 0.28.0, `output_materialization` can turn those four `table` datamarts
into views (see [output materialization](/configuration/package-settings#output-materialization)).
