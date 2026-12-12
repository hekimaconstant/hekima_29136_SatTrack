from __future__ import annotations

import os
import re
from dataclasses import dataclass
from typing import Any

try:
    import oracledb
except ImportError as exc:  # pragma: no cover - reported at runtime
    oracledb = None  # type: ignore[assignment]


class DatabaseConfigError(RuntimeError):
    """Raised when Oracle connection details are absent or invalid."""


@dataclass(frozen=True)
class OracleConfig:
    user: str
    password: str
    dsn: str
    schema: str


def read_oracle_config(secrets: Any = None) -> OracleConfig:
    """Read credentials from Streamlit secrets first, then environment variables."""
    values: dict[str, Any] = {}
    if secrets is not None:
        try:
            section = secrets.get("oracle", {})
            if section:
                values = dict(section)
        except Exception:
            values = {}

    user = str(values.get("user") or os.getenv("ORACLE_USER", "")).strip()
    password = str(values.get("password") or os.getenv("ORACLE_PASSWORD", ""))
    dsn = str(values.get("dsn") or os.getenv("ORACLE_DSN", "")).strip()
    schema = str(values.get("schema") or os.getenv("ORACLE_SCHEMA", user)).strip().upper()

    if not user or not password or not dsn:
        raise DatabaseConfigError(
            "Missing Oracle details. Set [oracle].user, [oracle].password and [oracle].dsn in .streamlit/secrets.toml, "
            "or set ORACLE_USER, ORACLE_PASSWORD and ORACLE_DSN environment variables."
        )
    if not re.fullmatch(r"[A-Z][A-Z0-9_$#]*", schema):
        raise DatabaseConfigError("ORACLE_SCHEMA must be a valid Oracle schema identifier.")
    return OracleConfig(user=user, password=password, dsn=dsn, schema=schema)


def build_pool(user: str, password: str, dsn: str):
    """Create a small python-oracledb pool using Thin mode by default."""
    if oracledb is None:
        raise DatabaseConfigError("python-oracledb is not installed. Run: pip install -r requirements.txt")
    return oracledb.create_pool(
        user=user,
        password=password,
        dsn=dsn,
        min=1,
        max=4,
        increment=1,
        ping_interval=60,
        stmtcachesize=40,
    )
