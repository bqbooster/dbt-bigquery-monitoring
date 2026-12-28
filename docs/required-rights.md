---
sidebar_position: 3
slug: /required-rights
---

# Required rights

To use this package, you will need to grant permissions to the Service Account that dbt uses to connect to BigQuery.

There are various ways to add required permissions to leverage the extension.

## "YOLO" mode

The simplest way is to give BQ admin access role:

- [BigQuery Admin](https://cloud.google.com/bigquery/docs/access-control#bigquery.admin) can do pretty much everything in BigQuery (so more than enough)

It's great for testing but not recommended for production where you'd rather follow the principle of least privilege.

## Finer grain basic roles

Google provides some predefined roles that can be used to grant the necessary permissions to the service account that dbt uses to connect to BigQuery.

Here's the list of predefined roles that can be combined to cover the extension needs:

- [BigQuery Data Editor](https://cloud.google.com/bigquery/docs/access-control#bigquery.dataEditor) to list and modify datasets/tables
- [BigQuery User](https://cloud.google.com/bigquery/docs/access-control#bigquery.user) to run queries
- [BigQuery Resource Viewer](https://cloud.google.com/bigquery/docs/access-control#bigquery.resourceViewer) to access some metadata tables

## Custom roles

if you prefer to use custom roles, you can use the following permissions.
This list might not be exhaustive and you might need to add more permissions depending on your use case but it should be a good start:

- **bigquery.jobs.create** - To Create BigQuery request
- **bigquery.tables.get** - To access BigQuery tables data
- **bigquery.tables.list** - To access BigQuery tables data
- **bigquery.jobs.listAll** - To access BigQuery jobs data

  - At the organization or project level, depending on desired scope
  - Note that JOBS_BY_ORGANIZATION is only available to users with defined Google Cloud organizations. More information on permissions and access control in BigQuery can be found [here](https://cloud.google.com/bigquery/docs/access-control).

- **bigquery.reservations.list** - To [access BigQuery Reservations data](https://cloud.google.com/bigquery/docs/information-schema-reservations#required_permissions)
- **bigquery.capacityCommitments.list** - To [access BigQuery Reservations data](https://cloud.google.com/bigquery/docs/information-schema-reservations#required_permissions)
- **bigquery.reservationAssignments.list** - To [access BigQuery Reservations data](https://cloud.google.com/bigquery/docs/information-schema-reservations#required_permissions)
- **bigquery.config.get** - To read `INFORMATION_SCHEMA.PROJECT_OPTIONS`, `EFFECTIVE_PROJECT_OPTIONS`, and `ORGANIZATION_OPTIONS`
- **bigquery.config.update** - To read `INFORMATION_SCHEMA.PROJECT_OPTIONS_CHANGES` and `ORGANIZATION_OPTIONS_CHANGES`. `roles/bigquery.admin` includes this permission. Both changes models stay enabled. Organization options are views on `region-<region>.INFORMATION_SCHEMA` of the execution project and are not queried per project.
- **bigquery.datasets.listSharedDatasetUsage** - To read `INFORMATION_SCHEMA.SHARED_DATASET_USAGE`. `roles/bigquery.dataOwner` on the source project includes this permission. The model stays enabled
- **bigquery.rowAccessPolicies.get** and **bigquery.rowAccessPolicies.list** - To read `INFORMATION_SCHEMA.ROW_ACCESS_POLICIES`. `roles/bigquery.dataOwner`, `roles/bigquery.admin` and `roles/bigquery.securityAdmin` include them. The model is disabled by default

## Permissions per view

The permissions above cover the views the datamarts read. Which other views dbt queries depends on the mode:

- **Region mode:** most `INFORMATION_SCHEMA` models are ephemeral, so dbt only queries the views read by the models you build. The datamarts read `JOBS`, `JOBS_TIMELINE`, `RESERVATIONS_TIMELINE`, `TABLES`, `TABLE_OPTIONS`, `TABLE_STORAGE`, `PARTITIONS`, `SCHEMATA_OPTIONS`, `STREAMING_TIMELINE`, `WRITE_API_TIMELINE` and `RECOMMENDATIONS`. `dbt run -s dbt_bigquery_monitoring` also builds the `PROJECT_OPTIONS`, `EFFECTIVE_PROJECT_OPTIONS` and `PROJECT_OPTIONS_CHANGES` views and the `PARTITIONS` table.
- **Project mode:** every enabled `INFORMATION_SCHEMA` model is a table built for each project in `input_gcp_projects`, so dbt needs the permission of every enabled view in each project. Grant them, or disable the models you do not use with `+enabled: false` (keep the views listed above for region mode, the datamarts need them).

The permission of each enabled view, as listed in the [BigQuery `INFORMATION_SCHEMA` documentation](https://cloud.google.com/bigquery/docs/information-schema-intro) and in each model's SQL header:

| Permission | Views |
|---|---|
| `bigquery.jobs.listAll` | `JOBS`, `JOBS_BY_PROJECT`, `JOBS_TIMELINE`, `SESSIONS_BY_PROJECT` |
| `bigquery.jobs.list` | `JOBS_BY_USER`, `JOBS_TIMELINE_BY_USER`, `SESSIONS_BY_USER` |
| `bigquery.tables.get`, `bigquery.tables.list` | `TABLES`, `TABLE_OPTIONS`, `TABLE_STORAGE`, `TABLE_STORAGE_USAGE_TIMELINE`, `PARTITIONS`, `COLUMNS`, `COLUMN_FIELD_PATHS`, `TABLE_CONSTRAINTS`, `KEY_COLUMN_USAGE`, `CONSTRAINT_COLUMN_USAGE`, `VIEWS`, `MATERIALIZED_VIEWS`, `SEARCH_INDEX*`, `VECTOR_INDEX*` (`STREAMING_TIMELINE`, `WRITE_API_TIMELINE` and `TABLE_SNAPSHOTS` need `bigquery.tables.list` only) |
| `bigquery.routines.get`, `bigquery.routines.list` | `ROUTINES`, `ROUTINE_OPTIONS`, `PARAMETERS` (also listed for `TABLES` and `TABLE_OPTIONS`) |
| `bigquery.reservations.list`, `bigquery.reservationAssignments.list`, `bigquery.capacityCommitments.list` | `RESERVATIONS*`, `ASSIGNMENTS*`, `CAPACITY_COMMITMENTS*` |
| `bigquery.bireservations.get` | `BI_CAPACITIES`, `BI_CAPACITY_CHANGES` |
| `bigquery.config.get` / `bigquery.config.update` | `PROJECT_OPTIONS`, `EFFECTIVE_PROJECT_OPTIONS`, `ORGANIZATION_OPTIONS` / `PROJECT_OPTIONS_CHANGES`, `ORGANIZATION_OPTIONS_CHANGES` |
| `bigquery.datasets.get` | `SCHEMATA_LINKS`, `SCHEMATA_REPLICAS`, `OBJECT_PRIVILEGES` (with `bigquery.tables.getIamPolicy`) |
| `bigquery.reservations.listFailoverDatasets` | `SCHEMATA_REPLICAS_BY_FAILOVER_RESERVATION` |
| `bigquery.datasets.listSharedDatasetUsage` | `SHARED_DATASET_USAGE` |
| `bigquery.propertyGraphs.get`, `bigquery.propertyGraphs.list` | `PROPERTY_GRAPHS` |
| Permissions of each recommender | `RECOMMENDATIONS`, `INSIGHTS`: they only return the recommendations you may view, see [`INFORMATION_SCHEMA.RECOMMENDATIONS`](https://cloud.google.com/bigquery/docs/information-schema-recommendations) |

The folder and organization views, and the models listed as disabled in [using the package](/using-the-package#models-disabled-by-default), are not built unless you enable them. Folder views need the permission on the parent folder, organization views on the organization.

Optional sources need read access to their dataset: `bigquery.tables.getData` on the [audit logs](/configuration/audit-logs) sink table and on the [billing export](/configuration/gcp-billing) table (for example `roles/bigquery.dataViewer` on those datasets).
