from __future__ import annotations

import streamlit as st

from database import DatabaseConfigError, OracleStore, read_oracle_config
from repository import build_queries
from styles import apply_styles
from ui_helpers import (
    cached_pool,
    render_connection_instructions,
    show_database_error,
    sidebar_navigation,
)
from screens.alerts import page_alerts
from screens.analytics import page_analytics
from screens.audit import page_audit
from screens.conjunctions import page_conjunctions
from screens.database_health import page_database_health
from screens.etl import page_etl
from screens.overview import page_overview
from screens.passes import page_passes
from screens.satellites import page_satellites
from screens.stations import page_stations


st.set_page_config(
    page_title="SatTrack | Orbital Operations",
    page_icon=None,
    layout="wide",
    initial_sidebar_state="expanded",
)
apply_styles()


PAGES = {
    "Operations overview": page_overview,
    "ETL & data quality": page_etl,
    "Satellite catalog": page_satellites,
    "Conjunction events": page_conjunctions,
    "Pass scheduling": page_passes,
    "Ground stations": page_stations,
    "Alerts": page_alerts,
    "Analytics": page_analytics,
    "Audit & security": page_audit,
    "Database health": page_database_health,
}


def main() -> None:
    try:
        try:
            secrets = st.secrets
        except Exception:
            secrets = {}
        config = read_oracle_config(secrets)
    
    except DatabaseConfigError as exc:
        sidebar_navigation(None, False)
        render_connection_instructions()
        st.caption(f"Configuration: {exc}")
        return

    try:
        pool = cached_pool(config.user, config.password, config.dsn)
        store = OracleStore(pool=pool, schema=config.schema)
        sql = build_queries(store.schema)
        session = store.query(sql["SESSION_INFO"])
        connected = not session.empty
    
    except Exception as exc:
        sidebar_navigation(None, False)
        st.markdown('<div class="eyebrow">ORACLE CONNECTION</div>', unsafe_allow_html=True)
        st.title("Database connection failed")
        
        show_database_error(exc, "SatTrack could not connect to the configured Oracle service")
        st.write("Check that the Oracle listener and PDB service are running, the DSN is correct, and the account has the required grants.")
        st.code(f"Configured DSN: {config.dsn}\nConfigured schema: {config.schema}", language="text")
        return

    page = sidebar_navigation(store, connected)
    header_left, header_right = st.columns([4, 1])
    with header_left:
        st.markdown('<div class="small-meta">CONNECTED ORACLE WORKSPACE</div>', unsafe_allow_html=True)
    with header_right:
        st.markdown('<div class="status-line">DATABASE ONLINE</div>', unsafe_allow_html=True)

    try:
        PAGES[page](store, sql)
    except Exception as exc:
        show_database_error(exc, f"The {page.lower()} page could not be loaded")

    st.markdown('<div class="section-rule"></div>', unsafe_allow_html=True)
    st.caption("SatTrack · Oracle PL/SQL remains the source of business rules · All displayed times are UTC where indicated")


if __name__ == "__main__":
    main()
