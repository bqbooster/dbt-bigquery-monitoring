"""Numeric settings given as environment variables behave as numbers.

An environment variable is always text. DBT_BQ_MONITORING_LOOKBACK_WINDOW_DAYS=7
used to reach `lookback_window_days + 1` as the string "7", so dbt Core could not
parse the project.
"""

import json
import os
import re
import subprocess
from pathlib import Path

import pytest


REPO_ROOT = Path(__file__).resolve().parents[1]
INTEGRATION_TESTS_DIR = REPO_ROOT / "integration_tests"

# Macro suffix, environment variable, value. Every value differs from the default
# and from integration_tests/dbt_project.yml.
NUMERIC_VARIABLES = [
    ("per_billed_tb_price", "PER_BILLED_TB_PRICE", 5.5),
    ("free_tb_per_month", "FREE_TB_PER_MONTH", 2),
    ("hourly_slot_price", "HOURLY_SLOT_PRICE", 0.05),
    ("standard_payg_slot_price", "STANDARD_PAYG_SLOT_PRICE", 0.11),
    ("standard_commitment_1y_slot_price", "STANDARD_COMMITMENT_1Y_SLOT_PRICE", 0.12),
    ("standard_commitment_3y_slot_price", "STANDARD_COMMITMENT_3Y_SLOT_PRICE", 0.13),
    ("enterprise_payg_slot_price", "ENTERPRISE_PAYG_SLOT_PRICE", 0.14),
    ("enterprise_commitment_1y_slot_price", "ENTERPRISE_COMMITMENT_1Y_SLOT_PRICE", 0.15),
    ("enterprise_commitment_3y_slot_price", "ENTERPRISE_COMMITMENT_3Y_SLOT_PRICE", 0.16),
    ("enterprise_plus_payg_slot_price", "ENTERPRISE_PLUS_PAYG_SLOT_PRICE", 0.17),
    ("enterprise_plus_commitment_1y_slot_price", "ENTERPRISE_PLUS_COMMITMENT_1Y_SLOT_PRICE", 0.18),
    ("enterprise_plus_commitment_3y_slot_price", "ENTERPRISE_PLUS_COMMITMENT_3Y_SLOT_PRICE", 0.19),
    ("active_logical_storage_gb_price", "ACTIVE_LOGICAL_STORAGE_GB_PRICE", 0.21),
    ("long_term_logical_storage_gb_price", "LONG_TERM_LOGICAL_STORAGE_GB_PRICE", 0.22),
    ("active_physical_storage_gb_price", "ACTIVE_PHYSICAL_STORAGE_GB_PRICE", 0.23),
    ("long_term_physical_storage_gb_price", "LONG_TERM_PHYSICAL_STORAGE_GB_PRICE", 0.24),
    ("free_storage_gb_per_month", "FREE_STORAGE_GB_PER_MONTH", 11),
    ("bi_engine_gb_hourly_price", "BI_ENGINE_GB_HOURLY_PRICE", 0.25),
    ("lookback_window_days", "LOOKBACK_WINDOW_DAYS", 5),
    ("lookback_incremental_billing_window_days", "LOOKBACK_INCREMENTAL_BILLING_WINDOW_DAYS", 4),
    ("output_limit_size", "OUTPUT_LIMIT_SIZE", 50),
    ("output_partition_expiration_days", "TABLE_EXPIRATION_DAYS", 30),
]


def _dbt(*args: str, **overrides: str) -> subprocess.CompletedProcess[str]:
    env = os.environ.copy()
    env.update(
        {
            "DBT_PROFILES_DIR": ".",
            "DBT_ENV_SECRET_BIGQUERY_TEST_STORAGE_PROJECT": "dummy-project",
            "DBT_ENV_SECRET_BIGQUERY_TEST_EXECUTION_PROJECT": "dummy-project",
            "DBT_ENV_SECRET_BIGQUERY_TEST_LOCATION": "europe-west1",
            "GITHUB_SHA": "local",
        }
    )
    env.update(overrides)
    return subprocess.run(
        ["dbt", *args], cwd=INTEGRATION_TESTS_DIR, env=env, text=True, capture_output=True
    )


@pytest.fixture(scope="module")
def numeric_env() -> dict[str, str]:
    return {f"DBT_BQ_MONITORING_{suffix}": str(value) for _, suffix, value in NUMERIC_VARIABLES}


def test_the_list_covers_every_numeric_variable() -> None:
    source = (REPO_ROOT / "macros" / "variables.sql").read_text()
    in_macros = re.findall(r"force_number\(.*?'DBT_BQ_MONITORING_(\w+)'", source)
    assert sorted(in_macros) == sorted(suffix for _, suffix, _ in NUMERIC_VARIABLES)


def test_numeric_env_vars_are_numbers(numeric_env: dict[str, str]) -> None:
    expected = {name: value for name, _, value in NUMERIC_VARIABLES}
    result = _dbt(
        "run-operation",
        "assert_numeric_variables",
        "--args",
        json.dumps({"expected": expected}),
        **numeric_env,
    )
    assert result.returncode == 0, result.stdout + result.stderr


def test_project_parses_with_numeric_env_vars(tmp_path: Path, numeric_env: dict[str, str]) -> None:
    result = _dbt("parse", "--no-partial-parse", "--target-path", str(tmp_path), **numeric_env)
    assert result.returncode == 0, result.stdout + result.stderr

    nodes = json.loads((tmp_path / "manifest.json").read_text())["nodes"]
    expiration = {
        name: nodes[f"model.dbt_bigquery_monitoring.{name}"]["config"]["partition_expiration_days"]
        for name in ("compute_cost_per_hour", "jobs_costs_incremental")
    }
    assert expiration == {"compute_cost_per_hour": 30, "jobs_costs_incremental": 5}


def test_option_values_are_valid_sql_strings() -> None:
    result = _dbt("run-operation", "assert_sql_string_literal")
    assert result.returncode == 0, result.stdout + result.stderr
