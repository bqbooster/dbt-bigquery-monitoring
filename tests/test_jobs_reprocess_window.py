"""jobs_reprocess_window_hours is off by default and covers every table fed by jobs."""

import json
import os
import subprocess
from pathlib import Path

import pytest


REPO_ROOT = Path(__file__).resolve().parents[1]
MODELS_DIR = REPO_ROOT / "models" / "monitoring"
MACROS_DIR = REPO_ROOT / "macros"
ENV_VAR = "DBT_BQ_MONITORING_JOBS_REPROCESS_WINDOW_HOURS"


def _assert_hours(expected: int, *, dbt_vars: dict, env=None) -> subprocess.CompletedProcess:
    dbt_env = os.environ.copy()
    dbt_env.pop(ENV_VAR, None)
    dbt_env.pop("DBT_BQ_MONITORING_LOOKBACK_WINDOW_DAYS", None)
    dbt_env.update(
        {
            "DBT_PROFILES_DIR": ".",
            "DBT_ENV_SECRET_BIGQUERY_TEST_STORAGE_PROJECT": "dummy-project",
            "DBT_ENV_SECRET_BIGQUERY_TEST_EXECUTION_PROJECT": "dummy-project",
            # dbt scrubs DBT_ENV_SECRET_* values out of error text, so avoid "us".
            "DBT_ENV_SECRET_BIGQUERY_TEST_LOCATION": "europe-west1",
            "GITHUB_SHA": "local",
        }
    )
    dbt_env.update(env or {})
    return subprocess.run(
        [
            "dbt",
            "run-operation",
            "assert_jobs_reprocess_window_hours",
            "--args",
            json.dumps({"expected": expected}),
            "--vars",
            json.dumps(dbt_vars),
        ],
        cwd=REPO_ROOT / "integration_tests",
        env=dbt_env,
        text=True,
        capture_output=True,
    )


@pytest.mark.parametrize(
    ("dbt_vars", "env", "expected"),
    [
        ({}, {}, 0),
        ({"jobs_reprocess_window_hours": 6}, {}, 6),
        ({"jobs_reprocess_window_hours": " 6 "}, {}, 6),
        ({"lookback_window_days": 7, "jobs_reprocess_window_hours": 168}, {}, 168),
        # An environment variable outranks a dbt var, like the other settings.
        ({"jobs_reprocess_window_hours": 6}, {ENV_VAR: "0"}, 0),
    ],
)
def test_window_values(dbt_vars: dict, env: dict, expected: int) -> None:
    result = _assert_hours(expected, dbt_vars=dbt_vars, env=env)
    assert result.returncode == 0, result.stdout + result.stderr


@pytest.mark.parametrize("value", [-1, 169, "abc", "", "1.5", 1.5, True])
def test_window_rejects_out_of_range_and_non_integers(value) -> None:
    result = _assert_hours(
        0, dbt_vars={"lookback_window_days": 7, "jobs_reprocess_window_hours": value}
    )
    output = result.stdout + result.stderr
    assert result.returncode != 0, output
    assert (
        "jobs_reprocess_window_hours must be an integer from 0 to 24 * lookback_window_days (168)"
        in output
    )


def test_every_incremental_table_fed_by_jobs_follows_the_window() -> None:
    """Rewriting a table without the ones built from it would leave them out of step."""
    billing = {"compute_billing_per_hour", "storage_billing_per_hour"}
    helpers = (
        "jobs_done_incremental_hourly(",
        "get_partition_logic(",
        "compute_incremental_minute_filter(",
        "dbt_bigquery_monitoring_variable_jobs_reprocess_window_hours()",
    )
    incremental = {
        path.stem: path.read_text()
        for path in MODELS_DIR.rglob("*.sql")
        if "materialized='incremental'" in path.read_text()
    }
    assert billing < set(incremental)
    without_window = {
        name for name, sql in incremental.items() if not any(helper in sql for helper in helpers)
    }
    assert without_window == billing


def test_project_mode_deletes_and_inserts_the_same_window() -> None:
    source = (MACROS_DIR / "project_by_project_table.sql").read_text()
    # One condition, shared by the DELETE and by every project's INSERT.
    assert source.count("~ reprocess_window ~") == 1
    assert source.count("{{ where_condition }}") == 2


def test_minute_rollup_is_read_by_creation_time() -> None:
    """Its partitions come from creation_time, not from the audit log hour."""
    (path,) = MODELS_DIR.rglob("compute_rollup_per_minute.sql")
    assert "jobs_done_incremental_hourly(partition_field='creation_time')" in path.read_text()
