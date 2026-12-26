{{
   config(
    materialized='view',
    )
}}
WITH base AS (
SELECT
  project_id,
  dataset_id,
  storage_billing_model,
  SUM(total_logical_tb) AS total_logical_tb,
  SUM(total_physical_tb) AS total_physical_tb,
  SUM(logical_cost_monthly_forecast) AS logical_cost_monthly_forecast,
  SUM(physical_cost_monthly_forecast) AS physical_cost_monthly_forecast,
  ABS(SUM(logical_cost_monthly_forecast) - SUM(physical_cost_monthly_forecast)) AS storage_pricing_model_difference,
  SUM(
    IF(optimal_storage_billing_model = "LOGICAL",
       potential_savings,
    NULL)
  ) AS logical_part_potential_savings,
  SUM(
    IF(optimal_storage_billing_model = "PHYSICAL",
       potential_savings,
    NULL)
  ) AS physical_part_potential_savings,
  SUM(potential_savings) AS maximum_potential_savings
FROM {{ ref('storage_with_cost') }}
{#- The billing model is set per dataset: a switch also raises the cost of some tables, so every
    base table counts. Google makes the same forecast on base tables only: the bytes of clones and
    snapshots are overestimated in TABLE_STORAGE. See
    https://cloud.google.com/bigquery/docs/information-schema-table-storage #}
WHERE table_type = "BASE TABLE"
GROUP BY ALL
),

with_optimal AS (
  SELECT
  *,
  IF(logical_cost_monthly_forecast > physical_cost_monthly_forecast, "PHYSICAL", "LOGICAL") AS optimal_storage_billing_model,
  FROM base
)

SELECT
  *,
  storage_pricing_model_difference AS potential_savings
FROM with_optimal
WHERE
storage_billing_model != optimal_storage_billing_model
AND storage_pricing_model_difference > 0
ORDER BY potential_savings DESC
LIMIT {{ dbt_bigquery_monitoring_variable_output_limit_size() }}
