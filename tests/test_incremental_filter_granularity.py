"""Incremental lower bounds must match the partition granularity.

insert_overwrite replaces whole partitions, and dbt-bigquery declares
_dbt_max_partition as max(<partition field>), not the start of its partition.
A filter truncated finer than the partition rebuilds the latest partition from
a slice of its rows and drops the rest (for example a day-partitioned hour table
filtered from the latest hour loses every earlier hour of that day).
"""

import re
from pathlib import Path


REPO_ROOT = Path(__file__).resolve().parents[1]
MODELS_DIR = REPO_ROOT / "models"

_JINJA_COMMENT = re.compile(r"\{#.*?#\}", re.DOTALL)
_PARTITION_BY = re.compile(r"partition_by\s*=\s*\{(?P<body>.*?)\}", re.DOTALL)
_GRANULARITY = re.compile(r"[\"']granularity[\"']\s*:\s*[\"'](?P<value>\w+)[\"']")
_MINUTE_FILTER = re.compile(r"compute_incremental_minute_filter\((?P<args>[^)]*)\)")
_PARTITION_LOGIC = re.compile(r"get_partition_(?:logic|timestamp)\((?P<args>[^)]*)\)")


def _partition_granularity(source: str) -> str | None:
    match = _PARTITION_BY.search(source)
    if match is None:
        return None
    granularity = _GRANULARITY.search(match.group("body"))
    # dbt-bigquery defaults time partitioning to day.
    return (granularity.group("value") if granularity else "day").upper()


def _args(raw: str) -> list[str]:
    return [arg.strip().strip("'\"") for arg in raw.split(",") if arg.strip()]


def _filters(source: str) -> list[tuple[str, str]]:
    found = []
    for match in _MINUTE_FILTER.finditer(source):
        args = _args(match.group("args"))
        found.append((match.group(0), (args[1] if len(args) > 1 else "HOUR").upper()))
    for match in _PARTITION_LOGIC.finditer(source):
        args = _args(match.group("args"))
        found.append((match.group(0), (args[0] if args else "HOUR").upper()))
    return found


def test_incremental_filters_use_the_partition_granularity() -> None:
    offenders = []
    checked = 0
    for path in sorted(MODELS_DIR.rglob("*.sql")):
        source = _JINJA_COMMENT.sub("", path.read_text())
        granularity = _partition_granularity(source)
        if granularity is None:
            continue
        for call, filter_granularity in _filters(source):
            checked += 1
            if filter_granularity != granularity:
                offenders.append(
                    f"{path.relative_to(REPO_ROOT)}: {call} truncates to {filter_granularity}, "
                    f"partitions are {granularity}"
                )
    assert checked >= 4
    assert offenders == []


def test_day_partitioned_billing_windows_start_at_midnight() -> None:
    for name in ("compute_billing_per_hour.sql", "storage_billing_per_hour.sql"):
        (path,) = MODELS_DIR.rglob(name)
        source = path.read_text()
        assert _partition_granularity(source) == "DAY"
        assert "TIMESTAMP_TRUNC(TIMESTAMP_SUB(" in source
        assert "DAY), DAY)" in source
