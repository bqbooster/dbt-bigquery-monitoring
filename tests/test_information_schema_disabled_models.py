from pathlib import Path

import pytest


INFORMATION_SCHEMA_DIR = (
    Path(__file__).resolve().parents[1] / "models" / "information_schema"
)


@pytest.mark.parametrize(
    "model",
    [
        # Preview views
        "ai_indexes/information_schema_ai_indexes.sql",
        "ai_indexes/information_schema_ai_index_columns.sql",
        "search_indexes/information_schema_search_index_storage_usage_timeline_by_folder.sql",
        # Needs data owner, admin or security admin
        "access_control/information_schema_row_access_policies.sql",
    ],
)
def test_models_that_can_fail_a_default_run_are_disabled(model: str) -> None:
    source = (INFORMATION_SCHEMA_DIR / model).read_text()
    assert "enabled=false" in source.splitlines()[0]


def test_sessions_principal_subject_can_be_turned_off() -> None:
    for name in ("sessions_by_project", "sessions_by_user"):
        source = (
            INFORMATION_SCHEMA_DIR / "sessions" / f"information_schema_{name}.sql"
        ).read_text()
        assert (
            "{%- if dbt_bigquery_monitoring_variable_enable_principal_subject() %}"
            "principal_subject,{%- endif %}"
        ) in source
