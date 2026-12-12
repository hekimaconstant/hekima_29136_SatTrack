from __future__ import annotations

import html
from datetime import date, time, timedelta
from typing import Any

import streamlit as st

from database import OracleStore
from ui_helpers import combine_utc, format_object, frame_or_empty, read_options, section_heading, show_database_error, show_table

def page_passes(store: OracleStore, sql: dict[str, Any]) -> None:
    st.markdown('<div class="eyebrow">GROUND NETWORK / TELEMETRY</div>', unsafe_allow_html=True)
    st.title("Pass scheduling")
    st.caption("Review station allocations, check time-slot availability and schedule or resolve a pass through PL/SQL.")

    passes = frame_or_empty(store, sql["TRACKING_PASSES"])
    show_table(passes, height=340)

    try:
        satellites = read_options(store, sql["SATELLITE_OPTIONS"], "SATELLITE_ID", "OBJECT_LABEL")
        stations = read_options(store, sql["STATION_OPTIONS"], "STATION_ID", "STATION_LABEL")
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

