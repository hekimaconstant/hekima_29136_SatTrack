from __future__ import annotations

from datetime import date, time, timedelta
from typing import Any

import streamlit as st

from database import OracleStore
from ui_helpers import combine_utc, format_object, frame_or_empty, read_options, section_heading, show_database_error, show_table

def page_conjunctions(store: OracleStore, sql: dict[str, Any]) -> None:
    st.markdown('<div class="eyebrow">COLLISION AVOIDANCE / CLOSE APPROACH</div>', unsafe_allow_html=True)
    st.title("Conjunction events")
    st.caption("Inspect stored close-approach assessments or ingest a new event through PRC_INGEST_CONJUNCTION_EVENT.")

    filter_col, action_col = st.columns([1, 2])
    with filter_col:
        risk = st.selectbox("Risk level", ["All", "CRITICAL", "HIGH", "MEDIUM", "LOW"], key="conj_risk_filter")
        orbit = st.selectbox("Primary orbit", ["All", "LEO", "SSO", "MEO", "GEO", "HEO"], key="conj_orbit_filter")
    with action_col:
        st.markdown("**Stored event history**")
        df = frame_or_empty(
            store,
            sql["CONJUNCTIONS"],
            {"risk_level": None if risk == "All" else risk, "orbit_code": None if orbit == "All" else orbit},
        )
        show_table(df, height=390)

    st.markdown('<div class="section-rule"></div>', unsafe_allow_html=True)
    section_heading("Ingest conjunction assessment", "The PL/SQL procedure calculates the stored collision probability and risk level, then creates an alert for HIGH or CRITICAL events.")
    try:
        satellites = read_options(store, sql["SATELLITE_OPTIONS"], "SATELLITE_ID", "OBJECT_LABEL")
    except Exception as exc:
        show_database_error(exc, "Satellite options could not be loaded")
        return
    if len(satellites) < 2:
        st.warning("At least two satellite records are required to ingest a conjunction event.")
        return

    with st.form("ingest_conjunction_form"):
        a, b, c = st.columns(3)
        primary = a.selectbox("Primary object", satellites, format_func=format_object)
        secondary_options = [s for s in satellites if s[0] != primary[0]]
        secondary = b.selectbox("Secondary object", secondary_options, format_func=format_object)
        miss_distance = c.number_input("Miss distance (km)", min_value=0.0, max_value=100000.0, value=1.0, step=0.1, format="%.4f")
        d, e = st.columns(2)
        event_date = d.date_input("Closest approach date (UTC)", value=date.today() + timedelta(days=1))
        event_time = e.time_input("Closest approach time (UTC)", value=time(12, 0))
        ingest = st.form_submit_button("Ingest event")
    if ingest:
        try:
            altitude_df = store.query(
                f"SELECT altitude_km FROM {store.table('SATELLITES')} WHERE satellite_id = :sat_id",
                {"sat_id": primary[0]},
            )
            if not altitude_df.empty:
                preview_probability = store.function(
                    "FN_CALCULATE_RISK_SCORE",
                    "NUMBER",
                    [float(miss_distance), float(altitude_df.iloc[0]["ALTITUDE_KM"])],
                )
                st.caption(
                    "Risk probability preview from FN_CALCULATE_RISK_SCORE: "
                    f"{float(preview_probability):.8f}. The ingestion procedure recalculates the value before storing it."
                )
            event_id, risk_level = store.ingest_conjunction(
                primary_sat_id=primary[0],
                secondary_sat_id=secondary[0],
                closest_approach_utc=combine_utc(event_date, event_time),
                miss_distance_km=float(miss_distance),
            )
            st.success(f"Conjunction event {event_id} stored with risk level {risk_level}.")
            try:
                confirmed_severity = store.function("FN_GET_EVENT_SEVERITY", "VARCHAR", [event_id], size=20)
                st.caption(f"FN_GET_EVENT_SEVERITY confirms: {confirmed_severity}.")
            except Exception as fn_exc:
                st.warning(f"The event was stored, but the severity lookup could not be read: {fn_exc}")
            if risk_level in ("HIGH", "CRITICAL"):
                st.info("The PL/SQL procedure also attempted to create a PENDING operator alert.")
        except Exception as exc:
            show_database_error(exc, "Conjunction ingestion was not completed")

