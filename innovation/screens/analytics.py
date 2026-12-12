from __future__ import annotations

from typing import Any

import streamlit as st

from database import OracleStore
from ui_helpers import frame_or_empty, section_heading, show_database_error, show_table

def page_analytics(store: OracleStore, sql: dict[str, Any]) -> None:
    st.markdown('<div class="eyebrow">DECISION SUPPORT / WINDOW ANALYTICS</div>', unsafe_allow_html=True)
    st.title("Analytical reports")
    st.caption("The four SQL reports from plsql/analytics are presented against the connected Oracle data.")

    tab_names = [
        "Risk ranking",
        "Miss-distance trend",
        "Running pass total",
        "Station turnaround",
    ]
    tabs = st.tabs(tab_names)
    for tab, (key, (title, description, query_text)) in zip(tabs, sql["ANALYTICS"].items()):
        with tab:
            st.markdown(f"**{title}**")
            st.caption(description)
            df = frame_or_empty(store, query_text)
            if key == "risk_ranking" and not df.empty:
                top = df.head(20)
                if "COLLISION_PROBABILITY" in top:
                    chart_df = top[["CONJUNCTION_ID", "COLLISION_PROBABILITY"]].copy()
                    chart_df["CONJUNCTION_ID"] = chart_df["CONJUNCTION_ID"].astype(str)
                    st.bar_chart(chart_df.set_index("CONJUNCTION_ID"), height=260)
            elif key == "running_total" and not df.empty:
                if "RUNNING_CONTACT_MINS" in df:
                    station_codes = sorted(df["STATION_CODE"].dropna().astype(str).unique().tolist())
                    selected_code = st.selectbox("Station", station_codes, key="analytics_station") if station_codes else None
                    chart_df = df[df["STATION_CODE"].astype(str) == selected_code] if selected_code else df
                    if not chart_df.empty:
                        chart_df = chart_df.sort_values("PASS_START_UTC")
                        chart_series = chart_df.set_index("PASS_START_UTC")["RUNNING_CONTACT_MINS"].astype(float)
                        st.line_chart(chart_series, height=260)
            elif key == "turnaround" and not df.empty:
                if "TURNAROUND_STATUS" in df:
                    tight = df[df["TURNAROUND_STATUS"] == "TIGHT_TURNAROUND_WARNING"]
                    st.metric("Tight-turnaround warnings", f"{len(tight):,}")
            show_table(df, height=410)

    st.markdown('<div class="section-rule"></div>', unsafe_allow_html=True)
    section_heading("Bulk risk reclassification", "Calls PRC_BULK_RECLASSIFY_EVENTS using its explicit cursor and FORALL update. The database trigger still governs the DML.")
    with st.form("bulk_reclassify_form"):
        threshold = st.number_input("Minimum miss distance to process (km)", min_value=0.0, max_value=100000.0, value=0.0, step=0.1)
        run_bulk = st.form_submit_button("Run bulk reclassification")
    if run_bulk:
        try:
            processed = store.bulk_reclassify(float(threshold))
            st.success(f"Oracle reclassified {int(processed or 0):,} conjunction event(s).")
        except Exception as exc:
            show_database_error(exc, "Bulk reclassification was not completed")

