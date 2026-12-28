"""Region-scoped INFORMATION_SCHEMA names carry the project that runs the jobs.

BigQuery refuses to store a view with an unqualified `region-xx` reference when the
job runs in another project than the one storing the view, so these tests compile
with an execution project that differs from the storage project.
"""

import json
import os
import re
import subprocess
from pathlib import Path

import pytest


REPO_ROOT = Path(__file__).resolve().parents[1]
INTEGRATION_TESTS_DIR = REPO_ROOT / "integration_tests"
STORAGE_PROJECT = "storage-project"
EXECUTION_PROJECT = "execution-project"
REGION_REFERENCE = re.compile(r"(?:`([^`\n]+)`\.)?`region-[^`\n]+`")


def _dbt(*command: str, **env: str) -> str:
    dbt_env = os.environ.copy()
    # Package env vars outrank dbt --vars.
    for name in list(dbt_env):
        if name.startswith("DBT_BQ_MONITORING_"):
            dbt_env.pop(name)
    dbt_env.update(
        {
            "DBT_PROFILES_DIR": ".",
            "DBT_ENV_SECRET_BIGQUERY_TEST_STORAGE_PROJECT": STORAGE_PROJECT,
            "DBT_ENV_SECRET_BIGQUERY_TEST_EXECUTION_PROJECT": EXECUTION_PROJECT,
            "DBT_ENV_SECRET_BIGQUERY_TEST_LOCATION": "europe-west1",
            "GITHUB_SHA": "local",
        }
    )
    dbt_env.update(env)
    result = subprocess.run(
        ["dbt", *command], cwd=INTEGRATION_TESTS_DIR, env=dbt_env, text=True, capture_output=True
    )
    output = result.stdout + result.stderr
    assert result.returncode == 0, output
    return output


def _compile(target_path: Path, dbt_vars: dict) -> dict[str, dict]:
    """Compile every model that needs no warehouse, and return them by name."""
    _dbt(
        "compile",
        "--no-introspect",
        "--no-populate-cache",
        "--select",
        "package:dbt_bigquery_monitoring",
        "--exclude",
        "resource_type:unit_test",
        "config.materialized:incremental",
        # Counts the tables of each dataset while compiling.
        "information_schema_partitions",
        "--vars",
        # Explicit datasets keep the dataset discovery query from running.
        json.dumps({"input_datasets": ["proj-a.sales"], **dbt_vars}),
        "--target-path",
        str(target_path),
    )
    manifest = json.loads((target_path / "manifest.json").read_text())
    return {
        node["name"]: node
        for node in manifest["nodes"].values()
        if node["resource_type"] == "model"
        and node["package_name"] == "dbt_bigquery_monitoring"
        and node.get("compiled_code")
    }


@pytest.mark.parametrize(
    "dbt_vars",
    [
        {},
        # An explicit materialization builds plain views, even with input projects.
        {"input_gcp_projects": ["proj-a"], "google_information_schema_model_materialization": "view"},
    ],
    ids=["region_mode", "project_mode_with_views"],
)
def test_every_region_reference_names_the_execution_project(tmp_path: Path, dbt_vars: dict) -> None:
    models = _compile(tmp_path, dbt_vars)

    projects_by_model = {
        name: {match.group(1) for match in REGION_REFERENCE.finditer(node["compiled_code"])}
        for name, node in models.items()
    }
    reading = {name: projects for name, projects in projects_by_model.items() if projects}
    views = {name for name in reading if models[name]["config"]["materialized"] == "view"}

    # Guard against a selection that would make the check below pass on nothing.
    assert {"information_schema_jobs", "information_schema_organization_options"} <= set(reading)
    assert views
    assert {name: p for name, p in reading.items() if p != {EXECUTION_PROJECT}} == {}


def test_models_use_the_shared_macro() -> None:
    """Disabled models are not compiled, so check their source as well."""
    unqualified = [
        str(path.relative_to(REPO_ROOT))
        for path in (REPO_ROOT / "models").rglob("*.sql")
        if "`region-" in path.read_text()
    ]
    assert unqualified == []


@pytest.mark.parametrize("project", [EXECUTION_PROJECT, "example.com:legacy-project"])
def test_reference_quotes_the_execution_project(project: str) -> None:
    _dbt(
        "run-operation",
        "assert_information_schema_region_reference",
        "--args",
        json.dumps({"expected": f"`{project}`.`region-us`"}),
        DBT_ENV_SECRET_BIGQUERY_TEST_EXECUTION_PROJECT=project,
    )


def test_reference_falls_back_to_the_storage_project() -> None:
    """dbt Fusion leaves target.execution_project empty when the profile omits it."""
    _dbt(
        "run-operation",
        "assert_information_schema_region_reference",
        "--args",
        json.dumps({"expected": f"`{STORAGE_PROJECT}`.`region-us`"}),
        DBT_ENV_SECRET_BIGQUERY_TEST_EXECUTION_PROJECT="",
    )


def test_project_mode_reads_the_input_projects_only() -> None:
    query = f"SELECT * FROM `{EXECUTION_PROJECT}`.`region-us`.`INFORMATION_SCHEMA`.`JOBS`"
    projects = ["proj-a", EXECUTION_PROJECT]
    _dbt(
        "run-operation",
        "assert_project_by_project_queries",
        "--args",
        json.dumps(
            {
                "query": query,
                "expected": [query.replace(EXECUTION_PROJECT, project) for project in projects],
            }
        ),
        "--vars",
        json.dumps({"input_gcp_projects": projects}),
    )
