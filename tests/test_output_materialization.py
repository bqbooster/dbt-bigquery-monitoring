"""output_materialization drives the datamarts built as tables, and only those."""

import json
import os
import subprocess
from pathlib import Path

import pytest


REPO_ROOT = Path(__file__).resolve().parents[1]
INTEGRATION_TESTS_DIR = REPO_ROOT / "integration_tests"
ENV_VAR = "DBT_BQ_MONITORING_OUTPUT_MATERIALIZATION"
CONFIGURABLE_DATAMARTS = {
    "dataset_with_cost",
    "dbt_bigquery_monitoring_options",
    "most_repeated_models",
    "unused_tables",
}


def _parse(target_path: Path, *, dbt_vars=None, env=None) -> subprocess.CompletedProcess:
    dbt_env = os.environ.copy()
    dbt_env.pop(ENV_VAR, None)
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
    command = ["dbt", "parse", "--no-partial-parse", "--target-path", str(target_path)]
    if dbt_vars is not None:
        command.extend(["--vars", json.dumps(dbt_vars)])
    return subprocess.run(
        command, cwd=INTEGRATION_TESTS_DIR, env=dbt_env, text=True, capture_output=True
    )


def _materializations(target_path: Path, **kwargs) -> dict[str, str]:
    result = _parse(target_path, **kwargs)
    assert result.returncode == 0, result.stdout + result.stderr
    manifest = json.loads((target_path / "manifest.json").read_text())
    return {
        node["name"]: node["config"]["materialized"]
        for node in manifest["nodes"].values()
        if node["resource_type"] == "model" and node["package_name"] == "dbt_bigquery_monitoring"
    }


def test_only_table_datamarts_follow_the_setting(tmp_path: Path) -> None:
    default = _materializations(tmp_path / "default")
    as_view = _materializations(tmp_path / "view", dbt_vars={"output_materialization": "view"})

    assert {default[name] for name in CONFIGURABLE_DATAMARTS} == {"table"}
    changed = {name for name in default if default[name] != as_view[name]}
    assert changed == CONFIGURABLE_DATAMARTS
    assert {as_view[name] for name in CONFIGURABLE_DATAMARTS} == {"view"}


def test_environment_variable_outranks_the_dbt_var(tmp_path: Path) -> None:
    materializations = _materializations(
        tmp_path, dbt_vars={"output_materialization": "table"}, env={ENV_VAR: "view"}
    )
    assert materializations["unused_tables"] == "view"


@pytest.mark.parametrize("value", ["incremental", "ephemeral", ""])
def test_other_materializations_are_rejected(tmp_path: Path, value: str) -> None:
    result = _parse(tmp_path, dbt_vars={"output_materialization": value})
    output = result.stdout + result.stderr
    assert result.returncode != 0, output
    assert f"output_materialization must be 'table' or 'view', got: {value}" in output
