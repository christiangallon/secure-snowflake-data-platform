"""Unit tests for the data-quality framework."""

import os
import sys

sys.path.insert(0, os.path.abspath(os.path.join(os.path.dirname(__file__), "..")))

from data_quality import (  # noqa: E402
    Severity,
    check_email_format,
    check_not_null,
    check_range,
    check_unique,
    run_quality_suite,
)

GOOD_ROWS = [
    {"transaction_id": "1", "customer_email": "alice@example.com", "amount": "100.0"},
    {"transaction_id": "2", "customer_email": "bob@example.com", "amount": "250.5"},
]

BAD_ROWS = [
    {"transaction_id": "1", "customer_email": "", "amount": "-5"},
    {"transaction_id": "1", "customer_email": "not-an-email", "amount": "2000000"},
]


def test_not_null_passes_on_clean_data():
    result = check_not_null(GOOD_ROWS, "customer_email")
    assert result.passed
    assert result.failed_count == 0


def test_not_null_fails_on_empty():
    result = check_not_null(BAD_ROWS, "customer_email")
    assert not result.passed
    assert result.failed_count == 1


def test_unique_detects_duplicates():
    result = check_unique(BAD_ROWS, "transaction_id")
    assert not result.passed
    assert result.failed_count == 1


def test_unique_passes_on_distinct():
    result = check_unique(GOOD_ROWS, "transaction_id")
    assert result.passed


def test_email_format_warns_on_bad_email():
    result = check_email_format(BAD_ROWS, "customer_email")
    assert not result.passed
    assert result.severity is Severity.WARNING


def test_range_flags_out_of_bounds():
    result = check_range(BAD_ROWS, "amount", minimum=0.0, maximum=1_000_000.0)
    assert not result.passed
    # -5 and 2,000,000 are both out of range
    assert result.failed_count == 2


def test_range_passes_within_bounds():
    result = check_range(GOOD_ROWS, "amount", minimum=0.0, maximum=1_000_000.0)
    assert result.passed


def test_suite_overall_pass_ignores_warnings():
    from functools import partial

    checks = [
        partial(check_not_null, column="transaction_id"),
        partial(check_email_format, column="customer_email", severity=Severity.WARNING),
    ]
    # Row with a bad email but present transaction_id: warning only -> overall pass
    rows = [{"transaction_id": "1", "customer_email": "bad"}]
    report = run_quality_suite(rows, checks)
    assert report.passed is True


def test_suite_overall_fail_on_blocking():
    from functools import partial

    checks = [partial(check_not_null, column="transaction_id")]
    rows = [{"transaction_id": None}]
    report = run_quality_suite(rows, checks)
    assert report.passed is False
    assert "FAILED" in report.summary()
