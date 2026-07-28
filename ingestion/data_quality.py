"""
data_quality.py
---------------
Lightweight, dependency-free data quality framework used as a pre-load gate in
the ingestion pipeline. Checks run against a list of row dicts and produce a
structured result. The pipeline fails fast if any BLOCKING check fails, which
prevents dirty data from ever reaching the RAW layer.
"""

from __future__ import annotations

import logging
import re
from dataclasses import dataclass, field
from enum import Enum
from typing import Any, Callable, Sequence

logger = logging.getLogger(__name__)


class Severity(str, Enum):
    BLOCKING = "BLOCKING"   # fails the pipeline
    WARNING = "WARNING"     # logged but non-fatal


@dataclass
class CheckResult:
    name: str
    passed: bool
    severity: Severity
    failed_count: int
    detail: str = ""


@dataclass
class QualityReport:
    results: list[CheckResult] = field(default_factory=list)

    @property
    def passed(self) -> bool:
        """The dataset passes only if no BLOCKING check failed."""
        return all(r.passed for r in self.results if r.severity is Severity.BLOCKING)

    def add(self, result: CheckResult) -> None:
        self.results.append(result)
        level = logging.INFO if result.passed else logging.ERROR
        logger.log(
            level,
            "[%s] %s -> %s (%d offending rows) %s",
            result.severity.value,
            result.name,
            "PASS" if result.passed else "FAIL",
            result.failed_count,
            result.detail,
        )

    def summary(self) -> str:
        lines = ["Data Quality Report", "=" * 40]
        for r in self.results:
            status = "PASS" if r.passed else "FAIL"
            lines.append(f"  {status:4} | {r.severity.value:8} | {r.name} ({r.failed_count} bad rows)")
        lines.append("=" * 40)
        lines.append(f"Overall: {'PASSED' if self.passed else 'FAILED'}")
        return "\n".join(lines)


Rows = Sequence[dict[str, Any]]

_EMAIL_RE = re.compile(r"^[^@\s]+@[^@\s]+\.[^@\s]+$")


def check_not_null(rows: Rows, column: str, severity: Severity = Severity.BLOCKING) -> CheckResult:
    """Fail if any row has a null/empty value in the given column."""
    bad = [r for r in rows if r.get(column) in (None, "")]
    return CheckResult(
        name=f"not_null[{column}]",
        passed=len(bad) == 0,
        severity=severity,
        failed_count=len(bad),
        detail="" if not bad else f"{len(bad)} null values in {column}",
    )


def check_unique(rows: Rows, column: str, severity: Severity = Severity.BLOCKING) -> CheckResult:
    """Fail if the column contains duplicate values."""
    seen: set[Any] = set()
    dupes = 0
    for r in rows:
        val = r.get(column)
        if val in seen:
            dupes += 1
        seen.add(val)
    return CheckResult(
        name=f"unique[{column}]",
        passed=dupes == 0,
        severity=severity,
        failed_count=dupes,
        detail="" if dupes == 0 else f"{dupes} duplicate values in {column}",
    )


def check_email_format(rows: Rows, column: str, severity: Severity = Severity.WARNING) -> CheckResult:
    """Warn (or fail) on malformed email addresses."""
    bad = [r for r in rows if r.get(column) and not _EMAIL_RE.match(str(r[column]))]
    return CheckResult(
        name=f"email_format[{column}]",
        passed=len(bad) == 0,
        severity=severity,
        failed_count=len(bad),
        detail="" if not bad else f"{len(bad)} malformed emails in {column}",
    )


def check_range(
    rows: Rows,
    column: str,
    minimum: float,
    maximum: float,
    severity: Severity = Severity.BLOCKING,
) -> CheckResult:
    """Fail if numeric values fall outside [minimum, maximum]."""
    bad = 0
    for r in rows:
        val = r.get(column)
        try:
            num = float(val)  # type: ignore[arg-type]
        except (TypeError, ValueError):
            bad += 1
            continue
        if num < minimum or num > maximum:
            bad += 1
    return CheckResult(
        name=f"range[{column}:{minimum}-{maximum}]",
        passed=bad == 0,
        severity=severity,
        failed_count=bad,
        detail="" if bad == 0 else f"{bad} values outside [{minimum}, {maximum}] in {column}",
    )


def run_quality_suite(rows: Rows, checks: Sequence[Callable[[Rows], CheckResult]]) -> QualityReport:
    """Run a list of pre-bound checks and aggregate into a QualityReport."""
    report = QualityReport()
    for check in checks:
        report.add(check(rows))
    return report
