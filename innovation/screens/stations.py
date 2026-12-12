from __future__ import annotations

from typing import Any

import streamlit as st

from database import OracleStore
from ui_helpers import format_object, frame_or_empty, read_options, section_heading, show_database_error, show_table

def page_stations(store: OracleStore, sql: dict[str, Any]) -> None:
    st.markdown('<div class="eyebrow">GROUND NETWORK / STATION REGISTER</div>', unsafe_allow_html=True)
    st.title("Ground stations")
    st.caption("Station location, operational state and scheduled workload.")
    df = frame_or_empty(store, sql["GROUND_STATIONS"])
    if df.empty:
        return
    col1, col2 = st.columns([1, 2])
    with col1:
        st.metric("Registered stations", f"{len(df):,}")
    with col2:
        online = int((df["STATION_STATUS"] == "ONLINE").sum()) if "STATION_STATUS" in df else 0
        st.metric("Online stations", f"{online:,}")
    show_table(df, height=500)
    st.markdown('<div class="section-rule"></div>', unsafe_allow_html=True)
    section_heading("Station workload", "Pass counts are calculated by FN_GET_STATION_PASS_COUNT in Oracle.")
    try:
        options = read_options(store, sql["STATION_OPTIONS"], "STATION_ID", "STATION_LABEL")
        if not options:
            st.info("No ground stations are registered yet.")
            return
        selected = st.selectbox("Select station", options, format_func=format_object, key="station_workload_select")
        count_df = store.query(
            f"SELECT {store.schema}.FN_GET_STATION_PASS_COUNT("
            ":station_id, CAST(NULL AS TIMESTAMP), CAST(NULL AS TIMESTAMP)) AS PASS_COUNT FROM DUAL",
            {"station_id": selected[0]},
        )
        pass_count = count_df.iloc[0]["PASS_COUNT"] if not count_df.empty else 0
        st.metric("Scheduled passes", int(pass_count or 0))
    except Exception as exc:
        show_database_error(exc, "Station workload could not be calculated")

