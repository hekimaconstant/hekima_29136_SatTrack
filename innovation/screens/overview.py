from __future__ import annotations

import html
from typing import Any

import streamlit as st

from database import OracleStore
from ui_helpers import frame_or_empty, kpi, section_heading, show_database_error, show_table

def page_overview(store: OracleStore, sql: dict[str, Any]) -> None:
    st.markdown('<div class="eyebrow">MISSION CONTROL / LIVE DATABASE</div>', unsafe_allow_html=True)
    st.title("Satellite operations")
    st.caption("Catalog status, close-approach assessments and telemetry workload from the connected Oracle PDB.")

    counts = frame_or_empty(store, sql["DASHBOARD_COUNTS"])
    if counts.empty:
        return
    row = counts.iloc[0]

    cols = st.columns(6, gap="large")
    metrics = [
        ("SATELLITES", row.get("TOTAL_SATELLITES", 0), "catalog objects"),
        ("CONJUNCTIONS", row.get("TOTAL_CONJUNCTIONS", 0), "assessments"),
        ("HIGH / CRITICAL", row.get("HIGH_CRITICAL", 0), "priority events"),
        ("PENDING ALERTS", row.get("PENDING_ALERTS", 0), "awaiting acknowledgement"),
        ("ONLINE STATIONS", row.get("ONLINE_STATIONS", 0), "ground network"),
        ("TRACKING PASSES", row.get("TOTAL_PASSES", 0), "scheduled windows"),
    ]
    for col, (label, value, note) in zip(cols, metrics):
        with col:
            kpi(label, f"{int(value):,}", note)

    st.markdown('<div class="section-rule"></div>', unsafe_allow_html=True)
    left, right = st.columns([1.1, 1])
    with left:
        section_heading("Objects by orbital regime", "Current satellite catalog grouped by the normalized ORBIT_TYPES reference table.")
        orbit_df = frame_or_empty(store, sql["ORBIT_DISTRIBUTION"])
        if not orbit_df.empty:
            chart = orbit_df.set_index("ORBIT_CODE")["OBJECT_COUNT"].astype(int)
            st.bar_chart(chart.to_frame(), height=260)
        else:
            st.info("No orbital-regime counts are available.")
    with right:
        section_heading("Current risk distribution", "Conjunction records grouped by the stored risk level.")
        risk_df = frame_or_empty(
            store,
            f"SELECT risk_level AS RISK_LEVEL, COUNT(*) AS EVENT_COUNT "
            f"FROM {store.table('CONJUNCTION_EVENTS')} GROUP BY risk_level "
            f"ORDER BY CASE risk_level WHEN 'CRITICAL' THEN 1 WHEN 'HIGH' THEN 2 WHEN 'MEDIUM' THEN 3 ELSE 4 END",
        )
        if not risk_df.empty:
            st.bar_chart(risk_df.set_index("RISK_LEVEL")["EVENT_COUNT"].astype(int), height=260)
        else:
            st.info("No conjunction records are available.")

    section_heading("Latest conjunction assessments")
    recent = frame_or_empty(store, sql["RECENT_CONJUNCTIONS"])
    show_table(recent, height=300)

    try:
        rule_text = store.function("FN_CHECK_DML_RESTRICTION", "VARCHAR", ["SYSDATE"])
        st.markdown('<div class="section-rule"></div>', unsafe_allow_html=True)
        st.markdown("**Database DML policy**")
        if str(rule_text).upper().startswith("DENIED"):
            st.markdown(f'<div class="danger-line">{html.escape(str(rule_text))}</div>', unsafe_allow_html=True)
        else:
            st.markdown(f'<div class="status-line">{html.escape(str(rule_text))}</div>', unsafe_allow_html=True)
        st.caption("The database trigger remains authoritative. The interface displays the function result but does not enforce the rule in Python.")
    except Exception as exc:
        show_database_error(exc, "Could not read the PL/SQL DML policy")

