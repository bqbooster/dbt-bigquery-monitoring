"""force_bool reads boolean strings without case or surrounding spaces.

An environment variable set to "False" used to come back as the string
"False", which is truthy, so the toggle stayed on.
"""

import json
import os
import subprocess
from pathlib import Path

import pytest


REPO_ROOT = Path(__file__).resolve().parents[1]
INTEGRATION_TESTS_DIR = REPO_ROOT / "integration_tests"
ENV_VAR = "DBT_BQ_MONITORING_ENABLE_GCP_BILLING_EXPORT"


def _dbt_env(**overrides: str) -> dict[str, str]:
    env = os.environ.copy()
    env.pop(ENV_VAR, None)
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
    return env


def _run(expected_toggle: bool, env: dict[str, str]) -> subprocess.CompletedProcess:
    return subprocess.run(
        [
            "dbt",
            "run-operation",
            "assert_force_bool",
            "--args",
            json.dumps({"expected_toggle": expected_toggle}),
        ],
        cwd=INTEGRATION_TESTS_DIR,
        env=env,
        text=True,
        capture_output=True,
    )


@pytest.mark.parametrize(
    ("raw", "expected"),
    [("False", False), ("FALSE", False), (" false ", False), ("True", True), ("true", True)],
)
def test_env_toggle_is_case_insensitive(raw: str, expected: bool) -> None:
    result = _run(expected, _dbt_env(**{ENV_VAR: raw}))
    assert result.returncode == 0, result.stdout + result.stderr


def test_unset_toggle_keeps_its_default() -> None:
    result = _run(False, _dbt_env())
    assert result.returncode == 0, result.stdout + result.stderr
