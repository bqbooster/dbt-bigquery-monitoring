---
sidebar_position: 5.3
slug: /configuration/gcp-billing
---

# GCP Billing export

The GCP Billing export integration lets the package track **real dollar costs** for your BigQuery
queries and storage over time, instead of estimating them from bytes processed.

Without billing export, the package computes costs from pricing formulas (configurable in
[package settings](/configuration/package-settings)). With billing export, you get exact
invoice-level costs directly from GCP.

## What it enables

```mermaid
flowchart LR
    GCP["GCP Billing\n(Cloud Billing)"]
    BQ["BigQuery dataset\ngcp_billing_export_*"]
    PKG["dbt-bigquery-monitoring\ncompute_billing_per_hour\nstorage_billing_per_hour"]
    DM["Datamarts\ndaily_spend\nstorage_billing_per_hour"]

    GCP -- "Daily export\n(detailed usage)" --> BQ
    BQ --> PKG
    PKG --> DM

    style GCP fill:#f9d1c3,stroke:#e88366
    style BQ fill:#f9d1c3,stroke:#e88366
    style PKG fill:#c3e2f9,stroke:#66a9e8
    style DM fill:#e2f9c3,stroke:#a9e866
```

---

## Step 1 — Enable Cloud Billing export in GCP

Follow the [official GCP documentation](https://cloud.google.com/billing/docs/how-to/export-data-bigquery)
to set up the **detailed usage cost export** to BigQuery. The key steps are:

1. Open **Billing → Billing export** in the GCP Console.
2. Select **BigQuery export → Detailed usage cost**.
3. Choose a project and dataset where the export will be written.
4. Enable the export. GCP creates a table named `gcp_billing_export_resource_v1_<suffix>` in your dataset, where the suffix identifies the billing account.

The export only contains usage from the day you enable it onward, so the billing-based models have no history before that date.

:::tip

Use the **Detailed usage cost** export (not the Standard one) — it provides SKU-level
granularity which gives the package much more accurate per-job cost attribution.

:::

---

## Step 2 — Configure the package

Add the following variables to your `dbt_project.yml`:

```yml
# dbt_project.yml
vars:
  enable_gcp_billing_export: true
  gcp_billing_export_storage_project: 'my-billing-project'   # project that holds the export dataset
  gcp_billing_export_dataset: 'my_billing_dataset'           # dataset where GCP writes the export
  gcp_billing_export_table: 'gcp_billing_export_resource_v1_XXXXXX_XXXXXX_XXXXXX' # exact table name, suffix included
```

Or set them as environment variables:

```bash
export DBT_BQ_MONITORING_ENABLE_GCP_BILLING_EXPORT="true"
export DBT_BQ_MONITORING_GCP_BILLING_EXPORT_STORAGE_PROJECT="my-billing-project"
export DBT_BQ_MONITORING_GCP_BILLING_EXPORT_DATASET="my_billing_dataset"
export DBT_BQ_MONITORING_GCP_BILLING_EXPORT_TABLE="gcp_billing_export_resource_v1_XXXXXX_XXXXXX_XXXXXX"
```

The package reads `<gcp_billing_export_storage_project>.<gcp_billing_export_dataset>.<gcp_billing_export_table>` as is, so copy the table name exactly as it appears in the export dataset.

---

## Variables reference

| Variable | Environment Variable | Description | Default |
|---|---|---|---|
| `enable_gcp_billing_export` | `DBT_BQ_MONITORING_ENABLE_GCP_BILLING_EXPORT` | Toggle billing export integration | `false` |
| `gcp_billing_export_storage_project` | `DBT_BQ_MONITORING_GCP_BILLING_EXPORT_STORAGE_PROJECT` | GCP project containing the billing export dataset | required if enabled |
| `gcp_billing_export_dataset` | `DBT_BQ_MONITORING_GCP_BILLING_EXPORT_DATASET` | Dataset where GCP writes billing data | required if enabled |
| `gcp_billing_export_table` | `DBT_BQ_MONITORING_GCP_BILLING_EXPORT_TABLE` | Exact name of the export table, suffix included | required if enabled |
| `lookback_incremental_billing_window_days` | `DBT_BQ_MONITORING_LOOKBACK_INCREMENTAL_BILLING_WINDOW_DAYS` | Days to re-read for late-arriving billing records | `3` |

:::note

Billing rows can arrive or change after the usage day (see the
[GCP documentation](https://cloud.google.com/billing/docs/how-to/export-data-bigquery) for export timing).
The `lookback_incremental_billing_window_days` variable (default: `3`) controls how many days
`compute_billing_per_hour` and `storage_billing_per_hour` re-read on each incremental run
to pick up those rows.

:::

---

## What changes when it is enabled

When `enable_gcp_billing_export` is `true`:

- `compute_billing_per_hour` and `storage_billing_per_hour` are built from the export. They are disabled otherwise.
- `daily_spend` takes compute costs from `compute_billing_per_hour` instead of the pricing formula, and adds the storage category. Without the export, `daily_spend` has no storage rows.
- `compute_billing_per_hour` keeps BigQuery analysis SKUs and the BigQuery Reservation API and BI Engine services. `storage_billing_per_hour` keeps BigQuery storage SKUs.

The other datamarts (job, table and dataset costs) still use the pricing formulas.

---

## Verifying the setup

Check the resolved variables, then build the billing models (`gcp_billing_export_resource_v1` is ephemeral, so it cannot be run on its own):

```bash
dbt run-operation debug_dbt_bigquery_monitoring_variables
dbt run -s compute_billing_per_hour storage_billing_per_hour daily_spend
```

Then query the datamart:

```sql
SELECT
  day,
  cost_category,
  ROUND(SUM(cost), 2) AS total_cost
FROM {{ ref('daily_spend') }}
WHERE day >= TIMESTAMP_SUB(CURRENT_TIMESTAMP(), INTERVAL 7 DAY)
GROUP BY 1, 2
ORDER BY 1 DESC
```
