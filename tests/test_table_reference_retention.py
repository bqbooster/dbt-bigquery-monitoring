"""table_reference_retention_days is opt-in and never shorter than the lookback."""

import json
import os
import subprocess
from pathlib import Path

import pytest


REPO_ROOT = Path(__file__).resolve().parents[1]
INTEGRATION_TESTS_DIR = REPO_ROOT / "integration_tests"
STORAGE_MODELS = REPO_ROOT / "models" / "monitoring" / "storage"
ENV_VAR = "DBT_BQ_MONITORING_TABLE_REFERENCE_RETENTION_DAYS"


def _parse(target_path: Path, *, dbt_vars: dict, env=None) -> subprocess.CompletedProcess:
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
            "parse",
            "--no-partial-parse",
            "--target-path",
            str(target_path),
            "--vars",
            json.dumps(dbt_vars),
        ],
        cwd=INTEGRATION_TESTS_DIR,
        env=dbt_env,
        text=True,
        capture_output=True,
    )


@pytest.mark.parametrize(
    ("dbt_vars", "env", "expected"),
    [
        ({"lookback_window_days": 7}, {}, 7),
        ({"lookback_window_days": 7, "table_reference_retention_days": 7}, {}, 7),
        ({"lookback_window_days": 7, "table_reference_retention_days": 90}, {}, 90),
        ({"lookback_window_days": 7, "table_reference_retention_days": " 90 "}, {}, 90),
        # An environment variable outranks a dbt var, like the other settings.
        ({"lookback_window_days": 7, "table_reference_retention_days": 30}, {ENV_VAR: "90"}, 90),
    ],
)
def test_retention_sets_only_the_table_reference_expiration(
    tmp_path: Path, dbt_vars: dict, env: dict, expected: int
) -> None:
    result = _parse(tmp_path, dbt_vars=dbt_vars, env=env)
    assert result.returncode == 0, result.stdout + result.stderr
    manifest = json.loads((tmp_path / "manifest.json").read_text())
    expiration = {
        node["name"]: node["config"].get("partition_expiration_days")
        for node in manifest["nodes"].values()
    }
    assert expiration["table_reference_incremental"] == expected
    assert expiration["jobs_costs_incremental"] == 7


@pytest.mark.parametrize("value", [6, 0, -1, "abc", "", "30.5", 30.5, True])
def test_retention_rejects_short_and_non_integer_values(tmp_path: Path, value) -> None:
    result = _parse(
        tmp_path, dbt_vars={"lookback_window_days": 7, "table_reference_retention_days": value}
    )
    output = result.stdout + result.stderr
    assert result.returncode != 0, output
    assert (
        "table_reference_retention_days must be an integer greater than or equal to "
        "lookback_window_days (7)" in output
    )


def test_usage_datamarts_keep_the_lookback_window() -> None:
    """A longer retention must not widen what these two models aggregate."""
    write_only = (STORAGE_MODELS / "datamart" / "table" / "write_only_tables.sql").read_text()
    # The whole boundary day is what a table expiring after lookback_window_days still holds.
    assert "WHERE day >= {{ lower_boundary_no_data('DAY') }}" in write_only

    read_heavy = (STORAGE_MODELS / "datamart" / "table" / "read_heavy_tables.sql").read_text()
    assert (
        "WHERE day > TIMESTAMP_SUB(CURRENT_TIMESTAMP(), "
        "INTERVAL {{ dbt_bigquery_monitoring_variable_lookback_window_days() }} DAY)" in read_heavy
    )
