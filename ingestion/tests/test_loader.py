"""Unit tests for the Snowflake loader helper (no live connection required)."""

import os
import sys

import pytest

sys.path.insert(0, os.path.abspath(os.path.join(os.path.dirname(__file__), "..")))

import snowflake_loader as loader  # noqa: E402
from snowflake_loader import SnowflakeConfigError, _validate_identifier  # noqa: E402


def test_validate_identifier_accepts_qualified_name():
    # Should not raise
    _validate_identifier("RAW_DEV.INGEST.CUSTOMER_TRANSACTIONS")


def test_validate_identifier_accepts_quoted():
    _validate_identifier('"RAW_DEV"."INGEST"."TABLE_1"')


@pytest.mark.parametrize(
    "bad",
    [
        "raw; DROP TABLE users",
        "table--comment",
        "table name",
        "",
        "db..table",
    ],
)
def test_validate_identifier_rejects_injection(bad):
    with pytest.raises(ValueError):
        _validate_identifier(bad)


def test_require_env_raises_when_missing(monkeypatch):
    monkeypatch.delenv("SNOWFLAKE_ACCOUNT", raising=False)
    with pytest.raises(SnowflakeConfigError):
        loader._require_env("SNOWFLAKE_ACCOUNT")


def test_build_connection_kwargs_keypair(monkeypatch):
    monkeypatch.setenv("SNOWFLAKE_ACCOUNT", "acct")
    monkeypatch.setenv("SNOWFLAKE_USER", "svc_user")
    monkeypatch.setenv("SNOWFLAKE_PRIVATE_KEY_PATH", "/keys/rsa_key.p8")
    monkeypatch.delenv("SNOWFLAKE_PASSWORD", raising=False)

    kwargs = loader._build_connection_kwargs()
    assert kwargs["account"] == "acct"
    assert kwargs["private_key_file"] == "/keys/rsa_key.p8"
    assert kwargs["ocsp_fail_open"] is False
    assert "password" not in kwargs


def test_build_connection_kwargs_password_fallback(monkeypatch):
    monkeypatch.setenv("SNOWFLAKE_ACCOUNT", "acct")
    monkeypatch.setenv("SNOWFLAKE_USER", "svc_user")
    monkeypatch.delenv("SNOWFLAKE_PRIVATE_KEY_PATH", raising=False)
    monkeypatch.setenv("SNOWFLAKE_PASSWORD", "s3cret")

    kwargs = loader._build_connection_kwargs()
    assert kwargs["password"] == "s3cret"


def test_load_from_stage_rejects_bad_stage_path(monkeypatch):
    monkeypatch.setenv("SNOWFLAKE_ACCOUNT", "acct")
    monkeypatch.setenv("SNOWFLAKE_USER", "svc_user")
    monkeypatch.setenv("SNOWFLAKE_PASSWORD", "s3cret")
    with pytest.raises(ValueError):
        loader.load_from_stage("RAW.INGEST.T", "s3://not-a-stage/")
