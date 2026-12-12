from __future__ import annotations

import html
from datetime import date, datetime, time, timedelta
from typing import Any

import pandas as pd
import streamlit as st

from database import (
    DatabaseConfigError,
    OracleStore,
    build_pool,
    read_oracle_config,
)
from repository import build_queries


SQL: dict[str, Any] = {}


st.set_page_config(
    page_title="SatTrack | Orbital Operations",
    page_icon=None,
    layout="wide",
    initial_sidebar_state="expanded",
    
)




@st.cache_resource(show_spinner=False)
def cached_pool(user: str, password: str, dsn: str):
    return build_pool(user=user, password=password, dsn=dsn)


def show_database_error(exc: Exception, title: str = "Oracle operation failed") -> None:
    message = str(exc)
    if getattr(exc, "args", None):
        first = exc.args[0]
        message = getattr(first, "message", message) or message
    st.error(title)
    st.code(message, language="text")


def frame_or_empty(store: OracleStore, sql: str, binds: dict[str, Any] | None = None) -> pd.DataFrame:
    try:
        return store.query(sql, binds or {})
    except Exception as exc:
        show_database_error(exc, "The requested data could not be read")
        return pd.DataFrame()


def kpi(label: str, value: Any, note: str = "") -> None:
    st.markdown(
        f'<div class="kpi-block"><div class="kpi-label">{html.escape(str(label))}</div>'
        f'<div class="kpi-value">{html.escape(str(value))}</div>'
        f'<div class="kpi-note">{html.escape(str(note))}</div></div>',
        unsafe_allow_html=True,
    )


def section_heading(title: str, detail: str | None = None) -> None:
    st.subheader(title)
    if detail:
        st.caption(detail)


def combine_utc(day: date, clock: time) -> datetime:
    return datetime.combine(day, clock)


def show_table(df: pd.DataFrame, height: int = 440) -> None:
    if df.empty:
        st.info("No records match the current selection.")
        return
    st.dataframe(df, use_container_width=True, hide_index=True, height=height)


def format_object(option: tuple[Any, str]) -> str:
    return option[1]


def read_options(store: OracleStore, sql: str, value_col: str, label_col: str, allow_none: bool = False):
    df = store.query(sql)
    result = [(row[value_col], str(row[label_col])) for _, row in df.iterrows()]
    if allow_none:
        result.insert(0, (None, "Unassigned"))
    return result


def sidebar_navigation(store: OracleStore | None, connected: bool) -> str:
    with st.sidebar:
        st.markdown(
            '<div style="font:700 0.72rem Courier New,monospace;letter-spacing:.18em;color:#c28a6b;">SATTRACK / 21C</div>'
            '<div style="font:1.55rem Georgia,serif;color:#f0eee6;margin:.3rem 0 1rem 0;">Orbital operations</div>',
            unsafe_allow_html=True,
        )
        
        st.markdown('<div class="small-meta">WORKSPACE</div>', unsafe_allow_html=True)
        pages = [
            "Operations overview",
            "ETL & data quality",
            "Satellite catalog",
            "Conjunction events",
            "Pass scheduling",
            "Ground stations",
            "Alerts",
            "Analytics",
            "Audit & security",
            "Database health",
        ]
        selected = st.radio("Navigation", pages, label_visibility="collapsed")
        st.markdown("---")
        
        if connected and store is not None:
            try:
                st.markdown('<div class="small-meta">DATABASE SESSION</div>', unsafe_allow_html=True)
                st.markdown(f"`{store.schema}`")
                st.caption("Oracle connection active")
            except Exception:
                st.caption("Oracle session unavailable")
        else:
            st.caption("Oracle connection not configured")
        st.markdown("---")
        st.markdown(
            '<div class="small-meta">DATA PATH</div>'
            '<div style="font:0.72rem Courier New,monospace;color:#c0c9c5;line-height:1.65;">'
            'ORACLE PDB<br>PL/SQL RULES<br>STREAMLIT INTERFACE</div>',
            unsafe_allow_html=True,
        )
    return selected


def render_connection_instructions() -> None:
    st.markdown('<div class="eyebrow">CONNECTION REQUIRED</div>', unsafe_allow_html=True)
    st.title("Connect to the Oracle PDB")
    st.write(
        "This interface reads and writes through the PL/SQL objects in your database. "
        "It does not run a local sample database or replace the Oracle business rules."
    )
    st.warning("Add your Oracle connection details before starting the application.")
    st.markdown("**1. Create the local secrets file**")
    st.code(
        '[oracle]\n'
        'user = "HEKIMA_ADMIN"\n'
        'password = "YOUR_ORACLE_PASSWORD"\n'
        'dsn = "localhost:1521/tue_29136_hekima_SatelliteTracking_db"\n'
        'schema = "HEKIMA_ADMIN"',
        language="toml",
    )
    st.write("Save it as `.streamlit/secrets.toml` in the application folder. The supplied example file is named `secrets.toml.example`.")
    st.markdown("**2. Install and start**")
    st.code("python -m venv .venv\n.venv\\Scripts\\activate\npip install -r requirements.txt\nstreamlit run app.py", language="powershell")
    st.markdown("**3. Database permissions**")
    st.write(
        "The connecting account needs SELECT on the project tables and views, plus EXECUTE on the "
        "standalone procedures and functions used by the interface. An optional grant script is "
        "included in `sql/streamlit_app_grants.sql`. Do not use SYS for the application connection."
    )
