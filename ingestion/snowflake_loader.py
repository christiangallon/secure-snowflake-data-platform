"""
snowflake_loader.py
--------------------
Thin, secure wrapper around the Snowflake Python connector used by the
ingestion pipeline. Credentials are read exclusively from environment
variables (or a secrets manager) - never hardcoded. Uses key-pair auth by
default, which is the recommended mechanism for automated / CI-CD workloads.
"""

from __future__ import annotations

import logging
import os
from contextlib import contextmanager
from typing import Any, Iterator, Sequence

logger = logging.getLogger(__name__)


class SnowflakeConfigError(Exception):
    """Raised when required Snowflake configuration is missing."""


def _require_env(name: str) -> str:
    """Fetch a required environment variable or fail fast with a clear error."""
    value = os.environ.get(name)
    if not value:
        raise SnowflakeConfigError(
            f"Missing required environment variable: {name}. "
            "Configure Snowflake credentials via env vars or a secrets manager."
        )
    return value


def _build_connection_kwargs() -> dict[str, Any]:
    """
    Assemble connection parameters from the environment.

    Supports key-pair auth (preferred for automation) when
    SNOWFLAKE_PRIVATE_KEY_PATH is set, otherwise falls back to password auth.
    """
    kwargs: dict[str, Any] = {
        "account": _require_env("SNOWFLAKE_ACCOUNT"),
        "user": _require_env("SNOWFLAKE_USER"),
        "warehouse": os.environ.get("SNOWFLAKE_WAREHOUSE", "WH_INGESTION_DEV"),
        "role": os.environ.get("SNOWFLAKE_ROLE", "FR_PIPELINE_SERVICE"),
        "database": os.environ.get("SNOWFLAKE_DATABASE", "RAW_DEV"),
        "schema": os.environ.get("SNOWFLAKE_SCHEMA", "INGEST"),
        # Enforce TLS and abort on any certificate issues.
        "ocsp_fail_open": False,
    }

    private_key_path = os.environ.get("SNOWFLAKE_PRIVATE_KEY_PATH")
    if private_key_path:
        kwargs["private_key_file"] = private_key_path
        passphrase = os.environ.get("SNOWFLAKE_PRIVATE_KEY_PASSPHRASE")
        if passphrase:
            kwargs["private_key_file_pwd"] = passphrase
    else:
        # Password auth fallback (discouraged for automation).
        kwargs["password"] = _require_env("SNOWFLAKE_PASSWORD")

    return kwargs


@contextmanager
def get_connection() -> Iterator[Any]:
    """
    Context manager yielding a Snowflake connection, guaranteeing cleanup.

    The `snowflake.connector` import is deferred so this module can be imported
    (and unit-tested) in environments where the connector is not installed.
    """
    try:
        import snowflake.connector  # type: ignore
    except ImportError as exc:  # pragma: no cover - import guard
        raise SnowflakeConfigError(
            "snowflake-connector-python is not installed. "
            "Run: pip install -r requirements.txt"
        ) from exc

    conn = snowflake.connector.connect(**_build_connection_kwargs())
    logger.info("Opened Snowflake connection (account=%s)", os.environ.get("SNOWFLAKE_ACCOUNT"))
    try:
        yield conn
    finally:
        conn.close()
        logger.info("Closed Snowflake connection")


def load_from_stage(
    table: str,
    stage_path: str,
    file_format: str = "TYPE = CSV FIELD_OPTIONALLY_ENCLOSED_BY = '\"' SKIP_HEADER = 1",
) -> int:
    """
    Bulk-load data from the S3 external stage into a target table using COPY INTO.

    Parameterised via bound values where possible; table/stage identifiers are
    validated to guard against SQL injection since they cannot be bound.

    Returns the number of rows loaded.
    """
    _validate_identifier(table)
    if not stage_path.startswith("@"):
        raise ValueError("stage_path must reference a named stage, e.g. '@S3_STAGE/raw/'")

    copy_sql = (
        f"COPY INTO {table} "
        f"FROM {stage_path} "
        f"FILE_FORMAT = ({file_format}) "
        f"ON_ERROR = 'ABORT_STATEMENT' "
        f"PURGE = FALSE"
    )

    with get_connection() as conn:
        cur = conn.cursor()
        try:
            logger.info("Executing COPY INTO %s from %s", table, stage_path)
            cur.execute(copy_sql)
            rows_loaded = sum(row[3] for row in cur.fetchall()) if cur.rowcount else 0
            logger.info("Loaded %s rows into %s", rows_loaded, table)
            return int(rows_loaded)
        finally:
            cur.close()


def execute(sql: str, params: Sequence[Any] | None = None) -> list[tuple]:
    """Execute an arbitrary parameterised statement and return all rows."""
    with get_connection() as conn:
        cur = conn.cursor()
        try:
            cur.execute(sql, params or [])
            return cur.fetchall()
        finally:
            cur.close()


def _validate_identifier(identifier: str) -> None:
    """
    Validate a SQL identifier (table/schema name). Snowflake identifiers may be
    fully-qualified (DB.SCHEMA.TABLE); each part must be alphanumeric/underscore.
    """
    parts = identifier.split(".")
    for part in parts:
        cleaned = part.strip('"')
        if not cleaned or not all(c.isalnum() or c == "_" for c in cleaned):
            raise ValueError(f"Invalid SQL identifier: {identifier!r}")
