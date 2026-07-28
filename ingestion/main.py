"""
main.py
-------
Entry point for the ingestion pipeline. Orchestrates:
  1. Reading source records (CSV from the local landing dir or S3 stage).
  2. Running the data-quality gate.
  3. Loading validated data into the Snowflake RAW layer via COPY INTO.

Designed to run as a containerised job (see Dockerfile) triggered by CI/CD or
an orchestrator (Airflow / Snowflake Tasks). Exits non-zero on any failure so
the orchestrator can alert and retry.
"""

from __future__ import annotations

import argparse
import csv
import logging
import sys
from functools import partial
from pathlib import Path

from data_quality import (
    Severity,
    check_email_format,
    check_not_null,
    check_range,
    check_unique,
    run_quality_suite,
)

logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s | %(levelname)s | %(name)s | %(message)s",
)
logger = logging.getLogger("ingestion")


def read_csv(path: Path) -> list[dict]:
    """Read a CSV file into a list of dict rows."""
    if not path.exists():
        raise FileNotFoundError(f"Source file not found: {path}")
    with path.open(newline="", encoding="utf-8") as fh:
        return list(csv.DictReader(fh))


def build_checks():
    """Define the data-quality suite for the customer transactions dataset."""
    return [
        partial(check_not_null, column="transaction_id"),
        partial(check_unique, column="transaction_id"),
        partial(check_not_null, column="customer_email"),
        partial(check_email_format, column="customer_email", severity=Severity.WARNING),
        partial(check_range, column="amount", minimum=0.0, maximum=1_000_000.0),
    ]


def run(source: Path, target_table: str, stage_path: str | None, dry_run: bool) -> int:
    """Execute the full ingestion pipeline. Returns a process exit code."""
    logger.info("Starting ingestion: source=%s target=%s dry_run=%s", source, target_table, dry_run)

    rows = read_csv(source)
    logger.info("Read %d source rows", len(rows))

    report = run_quality_suite(rows, build_checks())
    print(report.summary())

    if not report.passed:
        logger.error("Data quality gate FAILED - aborting load to protect RAW layer")
        return 2

    if dry_run:
        logger.info("Dry run complete - skipping Snowflake load")
        return 0

    # Deferred import so quality-only / dry-run flows don't require the connector.
    from snowflake_loader import load_from_stage

    if not stage_path:
        logger.error("stage_path is required for a real load (use --stage-path)")
        return 3

    rows_loaded = load_from_stage(target_table, stage_path)
    logger.info("Ingestion complete: %d rows loaded into %s", rows_loaded, target_table)
    return 0


def parse_args(argv: list[str] | None = None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="Secure Snowflake ingestion pipeline")
    parser.add_argument("--source", type=Path, required=True, help="Path to source CSV file")
    parser.add_argument(
        "--target-table",
        default="RAW_DEV.INGEST.CUSTOMER_TRANSACTIONS",
        help="Fully-qualified target table",
    )
    parser.add_argument(
        "--stage-path",
        default=None,
        help="Named stage path for COPY INTO, e.g. '@S3_STAGE/raw/transactions/'",
    )
    parser.add_argument(
        "--dry-run",
        action="store_true",
        help="Run quality checks only; do not load into Snowflake",
    )
    return parser.parse_args(argv)


def main(argv: list[str] | None = None) -> int:
    args = parse_args(argv)
    try:
        return run(args.source, args.target_table, args.stage_path, args.dry_run)
    except Exception as exc:  # noqa: BLE001 - top-level guard for clean exit code
        logger.exception("Ingestion failed: %s", exc)
        return 1


if __name__ == "__main__":
    sys.exit(main())
