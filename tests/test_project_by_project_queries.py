"""Project mode runs a query once per project only when the project changes what it reads."""

import json
import os
import subprocess
from pathlib import Path

import pytest


REPO_ROOT = Path(__file__).resolve().parents[1]
INTEGRATION_TESTS_DIR = REPO_ROOT / "integration_tests"
REGION_QUERY = "SELECT * FROM `region-us`.`INFORMATION_SCHEMA`.`JOBS`"
REF_QUERY = "SELECT * FROM `storage`.`monitoring`.`information_schema_jobs`"
DATASET_QUERY = "SELECT * FROM `proj-a`.`sales`.`INFORMATION_SCHEMA`.`SEARCH_INDEXES`"


def _assert_queries(projects: list[str], query: str, expected: list[str]) -> None:
    env = os.environ.copy()
    # Env vars outrank dbt --vars.
    env.pop("DBT_BQ_MONITORING_GCP_PROJECTS", None)
    env.update(
        {
            "DBT_PROFILES_DIR": ".",
            "DBT_ENV_SECRET_BIGQUERY_TEST_STORAGE_PROJECT": "dummy-project",
            "DBT_ENV_SECRET_BIGQUERY_TEST_EXECUTION_PROJECT": "dummy-project",
            "DBT_ENV_SECRET_BIGQUERY_TEST_LOCATION": "europe-west1",
            "GITHUB_SHA": "local",
        }
    )
    result = subprocess.run(
        [
            "dbt",
            "run-operation",
            "assert_project_by_project_queries",
            "--args",
            json.dumps({"query": query, "expected": expected}),
            "--vars",
            json.dumps({"input_gcp_projects": projects}),
        ],
        cwd=INTEGRATION_TESTS_DIR,
        env=env,
        text=True,
        capture_output=True,
    )
    assert result.returncode == 0, result.stdout + result.stderr


@pytest.mark.parametrize("projects", [["proj-a"], ["proj-a", "proj-b", "proj-c"]])
def test_region_query_reads_each_project(projects: list[str]) -> None:
    _assert_queries(
        projects,
        REGION_QUERY,
        [REGION_QUERY.replace("`region-", f"`{project}`.`region-") for project in projects],
    )


@pytest.mark.parametrize("query", [REF_QUERY, DATASET_QUERY])
@pytest.mark.parametrize("projects", [["proj-a"], ["proj-a", "proj-b", "proj-c"]])
def test_query_without_region_runs_once(projects: list[str], query: str) -> None:
    """The query already covers every project: running it per project repeats its rows."""
    _assert_queries(projects, query, [query])
