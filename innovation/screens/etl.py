from __future__ import annotations

import html
from typing import Any

import pandas as pd
import streamlit as st

from database import OracleStore
from ui_helpers import section_heading, show_table

def page_etl(store: OracleStore, sql: dict[str, Any]) -> None:
    st.markdown('<div class="eyebrow">DATA PREPARATION / ETL MONITORING</div>', unsafe_allow_html=True)
    st.title("ETL and data quality")
    st.caption("Staging-table volume, loaded operational tables and the row-change audit from the submitted cleaning script.")

    counts = frame_or_empty(store, sql["ETL_COUNTS"])
    if not counts.empty:
        show_table(counts, height=300)
    else:
        st.warning("ETL stage counts are unavailable. Confirm that 05_staging_load.sql, 06_clean.sql and 07_load_tables.sql have been run.")

    st.markdown('<div class="section-rule"></div>', unsafe_allow_html=True)
    section_heading("Cleaning audit", "ETL_CLEANING_LOG records the affected-row count for each cleanup operation.")
    cleaning = frame_or_empty(store, sql["ETL_CLEANING_LOG"])
    show_table(cleaning, height=360)

    st.markdown('<div class="section-rule"></div>', unsafe_allow_html=True)
    st.write(
        "The submitted workflow creates all-text staging tables, normalizes text and status values, "
        "removes duplicate NORAD identifiers, validates numeric/date conversions, then loads parent "
        "tables before dependent tracking and conjunction records."
    )
    st.info(
        "CSV import itself remains a SQL Developer Import Wizard / SQL*Loader step in the submitted project. "
        "This page monitors the Oracle staging and cleaning tables; it does not replace the SQL ETL scripts."
    )

