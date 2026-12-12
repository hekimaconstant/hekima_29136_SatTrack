from __future__ import annotations

import os
import re
from datetime import date, datetime, time
from dataclasses import dataclass
from typing import Any, Iterable

import pandas as pd

try:
    import oracledb
except ImportError as exc:
    oracledb = None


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


class OracleStore:
    """Small data-access layer for the submitted SatTrack Oracle schema."""

    def __init__(self, pool: Any, schema: str):
        self.pool = pool
        self.schema = schema.upper()
        if not re.fullmatch(r"[A-Z][A-Z0-9_$#]*", self.schema):
            raise DatabaseConfigError("Invalid schema identifier.")

    def table(self, name: str) -> str:
        if not re.fullmatch(r"[A-Z][A-Z0-9_$#]*", name.upper()):
            raise ValueError("Invalid object name.")
        return f"{self.schema}.{name.upper()}"

    def _connection(self):
        if self.pool is None:
            raise DatabaseConfigError("Oracle connection pool is not available.")
        return self.pool.acquire()

    def query(self, sql: str, binds: dict[str, Any] | None = None) -> pd.DataFrame:
        conn = self._connection()
        try:
            with conn.cursor() as cursor:
                cursor.arraysize = 500
                cursor.execute(sql, binds or {})
                columns = [item[0] for item in (cursor.description or [])]
                rows = cursor.fetchall() if columns else []
                return pd.DataFrame(rows, columns=columns)
        finally:
            conn.close()

    def function(
        self,
        name: str,
        return_kind: str,
        args: Iterable[Any],
        size: int = 200,
    ) -> Any:
        """Call a stored function. The function and schema names are validated constants."""
        if not re.fullmatch(r"FN_[A-Z0-9_$#]+", name.upper()):
            raise ValueError("Function name is not allowed.")
        values = list(args)
        if any(value == "SYSDATE" for value in values):
            # SYSDATE is passed only as an internal expression used by this application.
            exprs = ["SYSDATE" if value == "SYSDATE" else f":p{i}" for i, value in enumerate(values)]
            binds = {f"p{i}": value for i, value in enumerate(values) if value != "SYSDATE"}
        else:
            exprs = [f":p{i}" for i in range(len(values))]
            binds = {f"p{i}": value for i, value in enumerate(values)}

        block = f"BEGIN :result := {self.schema}.{name.upper()}({', '.join(exprs)}); END;"
        conn = self._connection()
        try:
            with conn.cursor() as cursor:
                kind = return_kind.upper()
                if oracledb is None:
                    raise DatabaseConfigError("python-oracledb is not installed.")
                if kind in ("NUMBER", "NUMERIC"):
                    out_var = cursor.var(oracledb.DB_TYPE_NUMBER)
                elif kind in ("DATE",):
                    out_var = cursor.var(oracledb.DB_TYPE_DATE)
                else:
                    out_var = cursor.var(oracledb.DB_TYPE_VARCHAR, size=size)
                binds["result"] = out_var
                cursor.execute(block, binds)
                return out_var.getvalue()
        finally:
            conn.close()

    def _callproc(self, name: str, params: list[Any], commit: bool = True) -> list[Any]:
        if not re.fullmatch(r"PRC_[A-Z0-9_$#]+", name.upper()):
            raise ValueError("Procedure name is not allowed.")
        conn = self._connection()
        try:
            with conn.cursor() as cursor:
                result = cursor.callproc(f"{self.schema}.{name.upper()}", params)
            if commit:
                conn.commit()
            return result
        except Exception:
            conn.rollback()
            raise
        finally:
            conn.close()

    def register_satellite(
        self,
        norad_cat_id: int,
        object_name: str,
        object_type: str,
        operator_id: int | None,
        orbit_code: str,
        launch_date: Any,
        inclination_deg: float,
        altitude_km: float,
        status: str,
    ) -> tuple[Any, Any]:
        if oracledb is None:
            raise DatabaseConfigError("python-oracledb is not installed.")
        conn = self._connection()
        try:
            with conn.cursor() as cursor:
                status_var = cursor.var(oracledb.DB_TYPE_VARCHAR, size=20)
                status_var.setvalue(0, status)
                operator_var = cursor.var(oracledb.DB_TYPE_NUMBER)
                operator_var.setvalue(0, operator_id)
                launch_var = cursor.var(oracledb.DB_TYPE_DATE)
                if isinstance(launch_date, date) and not isinstance(launch_date, datetime):
                    launch_date = datetime.combine(launch_date, time.min)
                launch_var.setvalue(0, launch_date)
                id_var = cursor.var(oracledb.DB_TYPE_NUMBER)
                cursor.callproc(
                    f"{self.schema}.PRC_REGISTER_SATELLITE",
                    [
                        norad_cat_id,
                        object_name,
                        object_type,
                        operator_var,
                        orbit_code,
                        launch_var,
                        inclination_deg,
                        altitude_km,
                        status_var,
                        id_var,
                    ],
                )
                new_id = id_var.getvalue()
                final_status = status_var.getvalue()
            conn.commit()
            return new_id, final_status
        except Exception:
            conn.rollback()
            raise
        finally:
            conn.close()

    def ingest_conjunction(
        self,
        primary_sat_id: int,
        secondary_sat_id: int,
        closest_approach_utc: Any,
        miss_distance_km: float,
    ) -> tuple[Any, Any]:
        if oracledb is None:
            raise DatabaseConfigError("python-oracledb is not installed.")
        conn = self._connection()
        try:
            with conn.cursor() as cursor:
                id_var = cursor.var(oracledb.DB_TYPE_NUMBER)
                risk_var = cursor.var(oracledb.DB_TYPE_VARCHAR, size=20)
                cursor.callproc(
                    f"{self.schema}.PRC_INGEST_CONJUNCTION_EVENT",
                    [primary_sat_id, secondary_sat_id, closest_approach_utc, miss_distance_km, id_var, risk_var],
                )
                event_id, risk = id_var.getvalue(), risk_var.getvalue()
            conn.commit()
            return event_id, risk
        except Exception:
            conn.rollback()
            raise
        finally:
            conn.close()

    def schedule_pass(
        self,
        satellite_id: int,
        station_id: int,
        pass_start_utc: Any,
        pass_end_utc: Any,
        max_elevation_deg: float,
        signal_quality_db: float | None,
    ) -> tuple[Any, Any]:
        if oracledb is None:
            raise DatabaseConfigError("python-oracledb is not installed.")
        conn = self._connection()
        try:
            with conn.cursor() as cursor:
                pass_var = cursor.var(oracledb.DB_TYPE_NUMBER)
                status_var = cursor.var(oracledb.DB_TYPE_VARCHAR, size=40)
                cursor.callproc(
                    f"{self.schema}.PRC_SCHEDULE_TELEMETRY_PASS",
                    [
                        satellite_id,
                        station_id,
                        pass_start_utc,
                        pass_end_utc,
                        max_elevation_deg,
                        signal_quality_db,
                        pass_var,
                        status_var,
                    ],
                )
                pass_id, schedule_status = pass_var.getvalue(), status_var.getvalue()
            conn.commit()
            return pass_id, schedule_status
        except Exception:
            conn.rollback()
            raise
        finally:
            conn.close()

    def resolve_conflict(
        self,
        satellite_id: int,
        primary_station_id: int,
        alternate_station_id: int | None,
        pass_start_utc: Any,
        pass_end_utc: Any,
        max_elevation_deg: float,
        mode: str,
    ) -> tuple[Any, Any, Any]:
        if oracledb is None:
            raise DatabaseConfigError("python-oracledb is not installed.")
        conn = self._connection()
        try:
            with conn.cursor() as cursor:
                mode_var = cursor.var(oracledb.DB_TYPE_VARCHAR, size=30)
                mode_var.setvalue(0, mode)
                alternate_var = cursor.var(oracledb.DB_TYPE_NUMBER)
                alternate_var.setvalue(0, alternate_station_id)
                cancelled_var = cursor.var(oracledb.DB_TYPE_NUMBER)
                pass_var = cursor.var(oracledb.DB_TYPE_NUMBER)
                cursor.callproc(
                    f"{self.schema}.PRC_RESOLVE_PASS_CONFLICT",
                    [
                        satellite_id,
                        primary_station_id,
                        alternate_var,
                        pass_start_utc,
                        pass_end_utc,
                        max_elevation_deg,
                        mode_var,
                        cancelled_var,
                        pass_var,
                    ],
                )
                final_mode = mode_var.getvalue()
                cancelled = cancelled_var.getvalue()
                new_pass_id = pass_var.getvalue()
            conn.commit()
            return cancelled, new_pass_id, final_mode
        except Exception:
            conn.rollback()
            raise
        finally:
            conn.close()

    def bulk_reclassify(self, minimum_miss_distance: float) -> Any:
        if oracledb is None:
            raise DatabaseConfigError("python-oracledb is not installed.")
        processed_var = None
        conn = self._connection()
        try:
            with conn.cursor() as cursor:
                processed_var = cursor.var(oracledb.DB_TYPE_NUMBER)
                cursor.callproc(
                    f"{self.schema}.PRC_BULK_RECLASSIFY_EVENTS",
                    [minimum_miss_distance, processed_var],
                )
                processed = processed_var.getvalue()
            conn.commit()
            return processed
        except Exception:
            conn.rollback()
            raise
        finally:
            conn.close()

    def call_safe_search(self, search_term: str) -> Any:
        if oracledb is None:
            raise DatabaseConfigError("python-oracledb is not installed.")
        conn = self._connection()
        try:
            with conn.cursor() as cursor:
                count_var = cursor.var(oracledb.DB_TYPE_NUMBER)
                cursor.callproc(
                    f"{self.schema}.PRC_SAFE_SATELLITE_SEARCH",
                    [search_term, count_var],
                )
                return count_var.getvalue()
        finally:
            conn.close()
