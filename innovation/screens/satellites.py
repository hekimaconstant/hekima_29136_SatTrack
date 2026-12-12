from __future__ import annotations

from datetime import date
from typing import Any

import streamlit as st

from database import OracleStore
from ui_helpers import format_object, frame_or_empty, read_options, section_heading, show_database_error, show_table

def page_satellites(store: OracleStore, sql: dict[str, Any]) -> None:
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
                sql["SATELLITES"],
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
            sql["SATELLITES"],
            {"search_term": None, "orbit_code": None, "operational_status": None},
        )
        show_table(initial, height=470)

    st.markdown('<div class="section-rule"></div>', unsafe_allow_html=True)
    section_heading("Register a space object", "The form calls the existing PL/SQL procedure; table constraints and triggers still apply.")
    try:
        operators = read_options(store, sql["OPERATOR_OPTIONS"], "OPERATOR_ID", "OPERATOR_NAME", allow_none=True)
        orbits = read_options(store, sql["ORBIT_OPTIONS"], "ORBIT_CODE", "ORBIT_LABEL")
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

