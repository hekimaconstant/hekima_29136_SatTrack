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


CUSTOM_CSS = """
<style>
:root {
    --paper: #f3f1e9;
    --paper-deep: #e8e5db;
    --ink: #1d2a30;
    --muted: #657278;
    --line: #c9cbc3;
    --nav: #202e34;
    --nav-soft: #31434a;
    --rust: #9a4e31;
    --green: #416a56;
    --red: #a13d34;
    --amber: #9b702c;
}
html, body, [data-testid="stAppViewContainer"] {
    background: var(--paper);
    color: var(--ink);
    font-family: Georgia, "Times New Roman", serif;
}
[data-testid="stHeader"] { background: transparent; }
[data-testid="stSidebar"] {
    background: var(--nav);
    border-right: 1px solid #3b4b50;
}
[data-testid="stSidebar"] * { color: #e9e8df; }
[data-testid="stSidebar"] [data-testid="stRadio"] label {
    font-family: "Courier New", monospace;
    font-size: 0.88rem;
}
[data-testid="stSidebar"] [data-testid="stMarkdownContainer"] p {
    color: #c0c9c5;
}
h1, h2, h3, h4 {
    color: var(--ink);
    font-family: Georgia, "Times New Roman", serif;
    letter-spacing: -0.025em;
}
h1 { font-size: clamp(2rem, 3vw, 2.8rem); font-weight: 500; }
h2 { font-size: 1.55rem; font-weight: 500; }
h3 { font-size: 1.15rem; font-weight: 600; }
p, label, li { line-height: 1.45; }
.eyebrow {
    color: var(--rust);
    font: 700 0.72rem "Courier New", monospace;
    letter-spacing: 0.14em;
    text-transform: uppercase;
    margin-bottom: 0.45rem;
}
.small-meta {
    color: var(--muted);
    font: 0.76rem "Courier New", monospace;
    letter-spacing: 0.04em;
}
.section-rule {
    border-top: 1px solid var(--line);
    margin: 0.75rem 0 1rem 0;
}
.kpi-label {
    color: var(--muted);
    font: 700 0.68rem "Courier New", monospace;
    letter-spacing: 0.10em;
    text-transform: uppercase;
}
.kpi-value {
    color: var(--ink);
    font: 500 1.9rem Georgia, "Times New Roman", serif;
    margin-top: 0.18rem;
}
.kpi-note {
    color: var(--muted);
    font: 0.72rem "Courier New", monospace;
    margin-top: 0.15rem;
}
.kpi-block {
    padding: 0.65rem 0.8rem 0.75rem 0;
    border-top: 2px solid var(--ink);
    min-height: 5.4rem;
}
.status-line {
    padding: 0.55rem 0.75rem;
    border-left: 3px solid var(--green);
    background: rgba(65,106,86,0.07);
    color: var(--ink);
    font: 0.82rem "Courier New", monospace;
}
.warning-line {
    padding: 0.55rem 0.75rem;
    border-left: 3px solid var(--amber);
    background: rgba(155,112,44,0.08);
    color: var(--ink);
    font: 0.82rem "Courier New", monospace;
}
.danger-line {
    padding: 0.55rem 0.75rem;
    border-left: 3px solid var(--red);
    background: rgba(161,61,52,0.07);
    color: var(--ink);
    font: 0.82rem "Courier New", monospace;
}
div[data-testid="stMetric"] {
    background: transparent;
    border: 0;
    border-top: 2px solid var(--ink);
    padding: 0.6rem 0.4rem 0.3rem 0;
}
div[data-testid="stMetricLabel"] {
    color: var(--muted);
    font: 700 0.68rem "Courier New", monospace;
    letter-spacing: 0.09em;
    text-transform: uppercase;
}
div[data-testid="stMetricValue"] {
    color: var(--ink);
    font: 500 1.8rem Georgia, "Times New Roman", serif;
}
.stButton > button, .stDownloadButton > button, button[kind="primary"] {
    border-radius: 2px;
    border: 1px solid var(--ink);
    background: var(--ink);
    color: #f4f1e9;
    box-shadow: none;
    font-family: "Courier New", monospace;
    letter-spacing: 0.02em;
    transition: none;
}
.stButton > button:hover, .stDownloadButton > button:hover {
    border-color: var(--rust);
    color: white;
    background: var(--rust);
}
.stTextInput input, .stNumberInput input, .stDateInput input, .stTimeInput input,
.stSelectbox div[data-baseweb="select"] > div, .stTextArea textarea {
    border-radius: 2px;
}
[data-testid="stDataFrame"] { border: 1px solid var(--line); }
[data-testid="stForm"] {
    border: 1px solid var(--line);
    border-radius: 2px;
    padding: 1rem;
    background: rgba(255,255,255,0.22);
}
[data-testid="stExpander"] {
    border: 1px solid var(--line);
    border-radius: 2px;
}
hr { border-color: var(--line); }
code, pre, .stCode {
    font-family: "Courier New", monospace !important;
}
footer { visibility: hidden; }
@media (max-width: 760px) {
    .kpi-block { min-height: auto; }
}
</style>
"""

st.markdown(CUSTOM_CSS, unsafe_allow_html=True)

from helpers import *



def page_overview(store: OracleStore) -> None:
    st.markdown('<div class="eyebrow">MISSION CONTROL / LIVE DATABASE</div>', unsafe_allow_html=True)
    st.title("Satellite operations")
    st.caption("Catalog status, close-approach assessments and telemetry workload from the connected Oracle PDB.")

    counts = frame_or_empty(store, SQL["DASHBOARD_COUNTS"])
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
        orbit_df = frame_or_empty(store, SQL["ORBIT_DISTRIBUTION"])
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
    recent = frame_or_empty(store, SQL["RECENT_CONJUNCTIONS"])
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


def page_etl(store: OracleStore) -> None:
    st.markdown(
        '<div class="eyebrow">DATA PREPARATION / ETL MONITORING</div>',
        unsafe_allow_html=True
    )
    st.title("ETL and data quality")
    st.caption(
        "Staging-table volume, loaded operational tables "
        "and the row-change audit."
    )

    # Check each table independently
    etl_objects = [
        "STG_SATELLITES_RAW",
        "STG_PASSES_CONJUNCTIONS_RAW",
        "ETL_CLEANING_LOG",
        "SATELLITES",
        "GROUND_STATIONS",
        "TRACKING_PASSES",
        "CONJUNCTION_EVENTS",
    ]

    count_rows = []
    object_errors = []

    for object_name in etl_objects:
        try:
            query = (
                f"SELECT COUNT(*) AS ROW_COUNT "
                f"FROM {store.table(object_name)}"
            )

            result = store.query(query)

            count = int(result.iloc[0]["ROW_COUNT"])

            count_rows.append({
                "STAGE_NAME": object_name,
                "ROW_COUNT": count,
                "STATUS": "Available"
            })

        except Exception as exc:
            message = str(exc)

            if getattr(exc, "args", None):
                message = (
                    getattr(exc.args[0], "message", message)
                    or message
                )

            object_errors.append((object_name, message))

            count_rows.append({
                "STAGE_NAME": object_name,
                "ROW_COUNT": None,
                "STATUS": "Unavailable"
            })

    # Display table counts
    count_frame = pd.DataFrame(count_rows)

    show_table(count_frame, height=300)

    # Display individual errors
    if object_errors:
        with st.expander(
            "Why some ETL objects are unavailable",
            expanded=True
        ):
            st.warning(
                "Some database objects could not be accessed. "
                "Check that they exist in the configured schema "
                "and that the connected user has SELECT privileges."
            )

            for object_name, message in object_errors:
                st.markdown(f"**{html.escape(object_name)}**")
                st.code(message, language="text")

    # Cleaning audit
    st.markdown(
        '<div class="section-rule"></div>',
        unsafe_allow_html=True
    )

    section_heading(
        "Cleaning audit",
        "ETL_CLEANING_LOG records the affected-row count "
        "for each cleanup operation."
    )

    try:
        cleaning = store.query(SQL["ETL_CLEANING_LOG"])

        show_table(cleaning, height=360)

    except Exception as exc:
        message = str(exc)

        if getattr(exc, "args", None):
            message = (
                getattr(exc.args[0], "message", message)
                or message
            )

        st.warning(
            "The cleaning audit could not be read. "
            "Confirm that 06_clean.sql completed and "
            "that the connected user has SELECT permission."
        )

        st.code(message, language="text")

    # ETL workflow explanation
    st.markdown(
        '<div class="section-rule"></div>',
        unsafe_allow_html=True
    )

    st.write(
        "The submitted workflow creates all-text staging tables, "
        "normalizes text and status values, removes duplicate "
        "NORAD identifiers, validates numeric/date conversions, "
        "then loads parent tables before dependent tracking "
        "and conjunction records."
    )

    st.info(
        "CSV import remains a SQL Developer Import Wizard / "
        "SQL*Loader step in the submitted project. "
        "This page monitors the Oracle staging and cleaning tables; "
        "it does not replace the SQL ETL scripts."
    )


def page_satellites(store: OracleStore) -> None:
    st.markdown('<div class="eyebrow">CATALOG / SPACE OBJECTS</div>', unsafe_allow_html=True)
    st.title("Satellite catalog")
    st.caption("Search orbital objects and register a new object through PRC_REGISTER_SATELLITE.")

    with st.form("satellite_search_form"):
        c1, c2, c3 = st.columns([2, 1, 1])
        search = c1.text_input("Object name or NORAD number", placeholder="e.g. ISS or 25544")
        orbit_choice = c2.selectbox("Orbit", ["All"] + ["LEO", "SSO", "MEO", "GEO", "HEO"])
        status_choice = c3.selectbox("Operational status", ["All", "OPERATIONAL", "DECAYING", "RETIRED", "DEORBITED"])
        submitted = st.form_submit_button("Search catalog")

    if submitted:
        try:
            safe_count = store.call_safe_search(search.strip()) if search.strip() else None
            like_value = f"%{search.strip().upper()}%" if search.strip() else None
            results = store.query(
                SQL["SATELLITES"],
                {
                    "search_term": like_value,
                    "orbit_code": None if orbit_choice == "All" else orbit_choice,
                    "operational_status": None if status_choice == "All" else status_choice,
                },
            )
            if safe_count is not None:
                st.caption(
                    f"PL/SQL object-name search returned {int(safe_count):,} name match(es); "
                    "the catalogue table also includes NORAD-number matches."
                )
            show_table(results, height=470)
        except Exception as exc:
            show_database_error(exc, "Satellite search was rejected")
    else:
        initial = frame_or_empty(
            store,
            SQL["SATELLITES"],
            {"search_term": None, "orbit_code": None, "operational_status": None},
        )
        show_table(initial, height=470)

    st.markdown('<div class="section-rule"></div>', unsafe_allow_html=True)
    section_heading("Register a space object", "The form calls the existing PL/SQL procedure; table constraints and triggers still apply.")
    try:
        operators = read_options(store, SQL["OPERATOR_OPTIONS"], "OPERATOR_ID", "OPERATOR_NAME", allow_none=True)
        orbits = read_options(store, SQL["ORBIT_OPTIONS"], "ORBIT_CODE", "ORBIT_LABEL")
    except Exception as exc:
        show_database_error(exc, "Lookup values could not be loaded")
        return

    if not orbits:
        st.warning("ORBIT_TYPES has no records. Load the reference data before registering a satellite.")
        return

    with st.form("register_satellite_form"):
        a, b, c = st.columns(3)
        norad = a.number_input("NORAD catalog number", min_value=1, max_value=999999999, step=1, value=60001)
        name = b.text_input("Object name", max_chars=120)
        object_type = c.selectbox("Object type", ["PAYLOAD", "DEBRIS"])
        d, e, f = st.columns(3)
        operator = d.selectbox("Operator", operators, format_func=format_object)
        orbit = e.selectbox("Orbital regime", orbits, format_func=format_object)
        status = f.selectbox("Operational status", ["OPERATIONAL", "DECAYING", "RETIRED"])
        g, h, i = st.columns(3)
        launch_known = g.checkbox("Launch date is known", value=True)
        launch_date = h.date_input("Launch date", value=date(2020, 1, 1), min_value=date(1957, 10, 4), disabled=not launch_known)
        inclination = i.number_input("Inclination (degrees)", min_value=0.0, max_value=180.0, value=51.6, step=0.1)
        altitude = st.number_input("Altitude (km)", min_value=100.0, max_value=100000.0, value=550.0, step=1.0)
        register = st.form_submit_button("Register satellite")

    st.caption("Rocket-body and UNKNOWN values are not offered here because the submitted procedure's allowed values do not match the table constraint. Align those rules before enabling them.")
    if register:
        if not name.strip():
            st.error("Enter an object name.")
        else:
            try:
                new_id, returned_status = store.register_satellite(
                    norad_cat_id=int(norad),
                    object_name=name.strip(),
                    object_type=object_type,
                    operator_id=operator[0],
                    orbit_code=orbit[0],
                    launch_date=launch_date if launch_known else None,
                    inclination_deg=float(inclination),
                    altitude_km=float(altitude),
                    status=status,
                )
                st.success(f"Satellite registered. Satellite ID: {new_id}; status: {returned_status}.")
            except Exception as exc:
                show_database_error(exc, "Satellite registration was not completed")


def page_conjunctions(store: OracleStore) -> None:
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
            SQL["CONJUNCTIONS"],
            {"risk_level": None if risk == "All" else risk, "orbit_code": None if orbit == "All" else orbit},
        )
        show_table(df, height=390)

    st.markdown('<div class="section-rule"></div>', unsafe_allow_html=True)
    section_heading("Ingest conjunction assessment", "The PL/SQL procedure calculates the stored collision probability and risk level, then creates an alert for HIGH or CRITICAL events.")
    try:
        satellites = read_options(store, SQL["SATELLITE_OPTIONS"], "SATELLITE_ID", "OBJECT_LABEL")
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


def page_passes(store: OracleStore) -> None:
    st.markdown('<div class="eyebrow">GROUND NETWORK / TELEMETRY</div>', unsafe_allow_html=True)
    st.title("Pass scheduling")
    st.caption("Review station allocations, check time-slot availability and schedule or resolve a pass through PL/SQL.")

    passes = frame_or_empty(store, SQL["TRACKING_PASSES"])
    show_table(passes, height=340)

    try:
        satellites = read_options(store, SQL["SATELLITE_OPTIONS"], "SATELLITE_ID", "OBJECT_LABEL")
        stations = read_options(store, SQL["STATION_OPTIONS"], "STATION_ID", "STATION_LABEL")
    except Exception as exc:
        show_database_error(exc, "Scheduling lookup values could not be loaded")
        return
    if not satellites or not stations:
        st.warning("Satellite and ground-station records are required before scheduling.")
        return

    with st.expander("Check satellite scheduling eligibility"):
        with st.form("satellite_eligibility_form"):
            eligible_satellite = st.selectbox(
                "Satellite to validate", satellites, format_func=format_object, key="eligibility_satellite"
            )
            validate_satellite = st.form_submit_button("Run FN_VALIDATE_SATELLITE_STATUS")
        if validate_satellite:
            try:
                validation_result = store.function(
                    "FN_VALIDATE_SATELLITE_STATUS", "VARCHAR", [eligible_satellite[0]], size=200
                )
                if str(validation_result).upper() == "VALID":
                    st.success("Satellite is eligible for tracking.")
                else:
                    st.warning(f"Validation result: {validation_result}")
            except Exception as exc:
                show_database_error(exc, "Satellite validation failed")

    st.markdown('<div class="section-rule"></div>', unsafe_allow_html=True)
    section_heading("Check a station time slot", "This preview calls FN_CHECK_STATION_AVAILABILITY. The scheduling procedure repeats validation before inserting.")
    with st.form("availability_form"):
        a, b, c = st.columns(3)
        station_check = a.selectbox("Ground station", stations, format_func=format_object, key="check_station")
        start_day = b.date_input("Start date (UTC)", value=date.today() + timedelta(days=1), key="check_start_day")
        start_clock = c.time_input("Start time (UTC)", value=time(8, 0), key="check_start_clock")
        d, e = st.columns(2)
        end_day = d.date_input("End date (UTC)", value=date.today() + timedelta(days=1), key="check_end_day")
        end_clock = e.time_input("End time (UTC)", value=time(8, 15), key="check_end_clock")
        check = st.form_submit_button("Check availability")
    if check:
        start_dt = combine_utc(start_day, start_clock)
        end_dt = combine_utc(end_day, end_clock)
        if end_dt <= start_dt:
            st.error("The end time must be later than the start time.")
        else:
            try:
                verdict = store.function("FN_CHECK_STATION_AVAILABILITY", "VARCHAR", [station_check[0], start_dt, end_dt], size=40)
                if verdict == "AVAILABLE":
                    st.markdown(f'<div class="status-line">{html.escape(str(station_check[1]))} — AVAILABLE</div>', unsafe_allow_html=True)
                else:
                    st.markdown(f'<div class="warning-line">{html.escape(str(station_check[1]))} — {html.escape(str(verdict))}</div>', unsafe_allow_html=True)
            except Exception as exc:
                show_database_error(exc, "Station availability check failed")

    st.markdown('<div class="section-rule"></div>', unsafe_allow_html=True)
    section_heading("Schedule a telemetry pass", "The procedure validates satellite state, station state, time overlap, duration and elevation.")
    with st.form("schedule_pass_form"):
        a, b = st.columns(2)
        selected_sat = a.selectbox("Satellite", satellites, format_func=format_object, key="schedule_sat")
        selected_station = b.selectbox("Station", stations, format_func=format_object, key="schedule_station")
        c, d = st.columns(2)
        pass_start_date = c.date_input("Pass start date (UTC)", value=date.today() + timedelta(days=1), key="schedule_start_date")
        pass_start_time = d.time_input("Pass start time (UTC)", value=time(8, 0), key="schedule_start_time")
        e, f = st.columns(2)
        pass_end_date = e.date_input("Pass end date (UTC)", value=date.today() + timedelta(days=1), key="schedule_end_date")
        pass_end_time = f.time_input("Pass end time (UTC)", value=time(8, 15), key="schedule_end_time")
        g, h = st.columns(2)
        elevation = g.number_input("Maximum elevation (degrees)", min_value=0.0, max_value=90.0, value=45.0, step=0.5)
        signal = h.number_input("Signal quality (dB)", min_value=0.0, max_value=100.0, value=20.0, step=0.5)
        schedule = st.form_submit_button("Schedule pass")
    if schedule:
        start_dt = combine_utc(pass_start_date, pass_start_time)
        end_dt = combine_utc(pass_end_date, pass_end_time)
        if end_dt <= start_dt:
            st.error("The pass end must be later than its start.")
        elif (end_dt - start_dt).total_seconds() / 60 > 240:
            st.error("A pass cannot exceed 240 minutes under PRC_SCHEDULE_TELEMETRY_PASS.")
        else:
            try:
                pass_id, schedule_status = store.schedule_pass(
                    satellite_id=selected_sat[0],
                    station_id=selected_station[0],
                    pass_start_utc=start_dt,
                    pass_end_utc=end_dt,
                    max_elevation_deg=float(elevation),
                    signal_quality_db=float(signal),
                )
                st.success(f"Pass {pass_id} — {schedule_status}.")
            except Exception as exc:
                show_database_error(exc, "Pass scheduling was not completed")

    st.markdown('<div class="section-rule"></div>', unsafe_allow_html=True)
    section_heading("Resolve a station conflict", "OVERRIDE cancels overlapping passes at the primary station. REROUTE attempts the alternate station.")
    with st.form("resolve_conflict_form"):
        a, b, c = st.columns(3)
        resolve_sat = a.selectbox("Priority satellite", satellites, format_func=format_object, key="resolve_sat")
        primary_station = b.selectbox("Primary station", stations, format_func=format_object, key="resolve_primary")
        mode = c.selectbox("Resolution mode", ["OVERRIDE", "REROUTE"])
        if mode == "REROUTE":
            alternate_options = [item for item in stations if item[0] != primary_station[0]]
            alternate_station = st.selectbox("Alternate station", alternate_options, format_func=format_object) if alternate_options else None
        else:
            alternate_station = None
        d, e = st.columns(2)
        resolve_day = d.date_input("Priority pass date (UTC)", value=date.today() + timedelta(days=1), key="resolve_day")
        resolve_start = e.time_input("Start time (UTC)", value=time(8, 5), key="resolve_start")
        f, g = st.columns(2)
        resolve_end_day = f.date_input("End date (UTC)", value=date.today() + timedelta(days=1), key="resolve_end_day")
        resolve_end = g.time_input("End time (UTC)", value=time(8, 20), key="resolve_end")
        elevation_resolve = st.number_input("Priority pass maximum elevation (degrees)", min_value=0.0, max_value=90.0, value=60.0, step=0.5, key="resolve_elevation")
        resolve = st.form_submit_button("Apply conflict resolution")
    if resolve:
        start_dt = combine_utc(resolve_day, resolve_start)
        end_dt = combine_utc(resolve_end_day, resolve_end)
        if end_dt <= start_dt:
            st.error("The pass end must be later than its start.")
        elif (end_dt - start_dt).total_seconds() / 60 > 240:
            st.error("A priority pass cannot exceed 240 minutes under PRC_SCHEDULE_TELEMETRY_PASS.")
        elif mode == "REROUTE" and alternate_station is None:
            st.error("An alternate station is required for REROUTE.")
        else:
            try:
                cancelled, new_pass_id, final_mode = store.resolve_conflict(
                    satellite_id=resolve_sat[0],
                    primary_station_id=primary_station[0],
                    alternate_station_id=alternate_station[0] if alternate_station else None,
                    pass_start_utc=start_dt,
                    pass_end_utc=end_dt,
                    max_elevation_deg=float(elevation_resolve),
                    mode=mode,
                )
                st.success(f"{final_mode}. New pass ID: {new_pass_id}. Cancelled passes: {cancelled}.")
            except Exception as exc:
                show_database_error(exc, "Conflict resolution was not completed")


def page_stations(store: OracleStore) -> None:
    st.markdown('<div class="eyebrow">GROUND NETWORK / STATION REGISTER</div>', unsafe_allow_html=True)
    st.title("Ground stations")
    st.caption("Station location, operational state and scheduled workload.")
    df = frame_or_empty(store, SQL["GROUND_STATIONS"])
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
        options = read_options(store, SQL["STATION_OPTIONS"], "STATION_ID", "STATION_LABEL")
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


def page_alerts(store: OracleStore) -> None:
    st.markdown('<div class="eyebrow">OPERATOR RESPONSE / NOTIFICATIONS</div>', unsafe_allow_html=True)
    st.title("Conjunction alerts")
    st.caption("Alerts created automatically by the conjunction-ingestion PL/SQL procedure for HIGH and CRITICAL events.")
    try:
        pending = store.query(SQL["PENDING_CRITICAL"])
        section_heading("Pending critical alerts")
        show_table(pending, height=260)
    except Exception as exc:
        st.warning("The pending-critical view could not be read. The general alert query is shown below where available.")
        show_database_error(exc, "View query failed")

    all_alerts = frame_or_empty(store, SQL["ALERTS"])
    section_heading("Alert history")
    show_table(all_alerts, height=420)
    st.caption("Acknowledgement updates are intentionally not exposed: the submitted project has no dedicated PL/SQL acknowledgement procedure, and the interface does not bypass database rules with direct UPDATE statements.")


def page_analytics(store: OracleStore) -> None:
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
    for tab, (key, (title, description, sql)) in zip(tabs, SQL["ANALYTICS"].items()):
        with tab:
            st.markdown(f"**{title}**")
            st.caption(description)
            df = frame_or_empty(store, sql)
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


def page_audit(store: OracleStore) -> None:
    st.markdown('<div class="eyebrow">COMPLIANCE / DATABASE SECURITY</div>', unsafe_allow_html=True)
    st.title("Audit and security")
    st.caption("The page reads the audit trail and displays the database rule. It does not alter audit records or simulate dates.")

    try:
        rule = store.function("FN_CHECK_DML_RESTRICTION", "VARCHAR", ["SYSDATE"], size=500)
        if str(rule).upper().startswith("DENIED"):
            st.markdown(f'<div class="danger-line">CURRENT DML POLICY — {html.escape(str(rule))}</div>', unsafe_allow_html=True)
        else:
            st.markdown(f'<div class="status-line">CURRENT DML POLICY — {html.escape(str(rule))}</div>', unsafe_allow_html=True)
    except Exception as exc:
        show_database_error(exc, "DML policy could not be checked")

    summary = frame_or_empty(store, SQL["AUDIT_SUMMARY"])
    if not summary.empty:
        section_heading("Audit summary", "Attempt totals grouped by operation and result.")
        show_table(summary, height=230)

    st.markdown('<div class="section-rule"></div>', unsafe_allow_html=True)
    section_heading("DML audit log", "Autonomous audit records created by PRC_LOG_DML_AUDIT from the database triggers.")
    a, b = st.columns(2)
    result_filter = a.selectbox("Result", ["All", "DENIED", "ALLOWED"], key="audit_result")
    table_filter = b.selectbox("Table", ["All", "SATELLITES", "CONJUNCTION_EVENTS", "TRACKING_PASSES"], key="audit_table")
    log = frame_or_empty(
        store,
        SQL["AUDIT_LOG"],
        {"action_result": None if result_filter == "All" else result_filter,
        "target_table": None if table_filter == "All" else table_filter},
    )
    show_table(log, height=430)

    st.markdown('<div class="section-rule"></div>', unsafe_allow_html=True)
    section_heading("Public holidays", "Dates stored in HOLIDAYS. The date-checking function should be verified against the rule defect identified in the project review.")
    holidays = frame_or_empty(store, SQL["HOLIDAYS"])
    show_table(holidays, height=250)

    with st.expander("Security model in the submitted SQL"):
        st.write("The project defines role_readonly_viewer, role_soc_analyst and role_db_auditor. The sample sat_viewer_user is granted read-only catalogue access. The SQL injection demonstration uses PRC_SAFE_SATELLITE_SEARCH with a bind variable and input filtering.")
        st.write("The app calls the stored procedures for changes. It uses bound parameters for queries and does not concatenate user input into SQL. Do not connect this application as SYS.")
        st.warning("The submitted SQL gives sat_viewer_user a hard-coded test password. Change it and keep real credentials outside source control before sharing the repository.")

    st.markdown('<div class="section-rule"></div>', unsafe_allow_html=True)
    section_heading("Safe satellite search procedure")
    with st.form("safe_search_form"):
        term = st.text_input("Search term", placeholder="Enter a satellite or operator name")
        run_search = st.form_submit_button("Run PRC_SAFE_SATELLITE_SEARCH")
    if run_search:
        if not term.strip():
            st.warning("Enter a search term first.")
        else:
            try:
                count = store.call_safe_search(term.strip())
                st.success(f"The PL/SQL procedure accepted the search and returned {int(count or 0):,} matching record(s).")
            except Exception as exc:
                show_database_error(exc, "The PL/SQL search procedure rejected the input")


def page_database_health(store: OracleStore) -> None:
    st.markdown('<div class="eyebrow">SCHEMA / OBJECT VALIDATION</div>', unsafe_allow_html=True)
    st.title("Database health")
    st.caption("Oracle session identity, object compilation status and stored compilation errors.")
    session = frame_or_empty(store, SQL["SESSION_INFO"])
    if not session.empty:
        row = session.iloc[0]
        a, b, c = st.columns(3)
        with a:
            kpi("SESSION USER", str(row.get("SESSION_USER", "-")), "connected principal")
        with b:
            kpi("DATABASE NAME", str(row.get("DB_NAME", "-")), "database")
        with c:
            kpi("CONTAINER", str(row.get("CON_NAME", "-")), "PDB")

    objects = frame_or_empty(store, SQL["OBJECT_STATUS"], {"schema_owner": store.schema})
    if not objects.empty:
        counts = objects["STATUS"].value_counts().to_dict() if "STATUS" in objects else {}
        cols = st.columns(3)
        for col, status_name in zip(cols, ["VALID", "INVALID", "OTHER"]):
            with col:
                if status_name == "OTHER":
                    value = sum(v for k, v in counts.items() if k not in ("VALID", "INVALID"))
                else:
                    value = counts.get(status_name, 0)
                st.metric(f"{status_name} OBJECTS", int(value))
        section_heading("Stored objects")
        show_table(objects, height=390)

    errors = frame_or_empty(store, SQL["OBJECT_ERRORS"], {"schema_owner": store.schema})
    section_heading("Compilation errors", "ALL_ERRORS for this schema. A valid package specification does not imply that its package body is valid.")
    show_table(errors, height=250)

    st.markdown('<div class="section-rule"></div>', unsafe_allow_html=True)
    st.markdown("**Project review note**")
    st.write(
        "The submitted source archive contains only one package SQL file, and that file creates a PACKAGE BODY despite being named as the specification. "
        "The included compilation screenshot shows PKG_CONJUNCTION_OPS as VALID and PKG_CONJUNCTION_OPS body as INVALID. "
        "Reconcile the source files and recompile the body before relying on that package in a live demo."
    )



def main() -> None:
    global SQL
    try:
        try:
            secrets = st.secrets
        except Exception:
            secrets = {}
        config = read_oracle_config(secrets)
    except DatabaseConfigError as exc:
        selected = sidebar_navigation(None, False)
        render_connection_instructions()
        st.caption(f"Configuration: {exc}")
        return

    try:
        pool = cached_pool(config.user, config.password, config.dsn)
        store = OracleStore(pool=pool, schema=config.schema)
        SQL = build_queries(store.schema)
        # A small query verifies both connectivity and the selected PDB.
        session = store.query(SQL["SESSION_INFO"])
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

    pages = {
        "Operations overview":  page_overview,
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
    try:
        pages[page](store)
    except Exception as exc:
        show_database_error(exc, f"The {page.lower()} page could not be loaded")

    st.markdown('<div class="section-rule"></div>', unsafe_allow_html=True)
    st.caption("SatTrack · Oracle PL/SQL remains the source of business rules · All displayed times are UTC where indicated")


if __name__ == "__main__":
    main()
