from __future__ import annotations

from typing import Any

import streamlit as st

from database import OracleStore
from ui_helpers import frame_or_empty, section_heading, show_database_error, show_table

def page_alerts(store: OracleStore, sql: dict[str, Any]) -> None:
    st.markdown('<div class="eyebrow">OPERATOR RESPONSE / NOTIFICATIONS</div>', unsafe_allow_html=True)
    st.title("Conjunction alerts")
    st.caption("Alerts created automatically by the conjunction-ingestion PL/SQL procedure for HIGH and CRITICAL events.")
    try:
        pending = store.query(sql["PENDING_CRITICAL"])
        section_heading("Pending critical alerts")
        show_table(pending, height=260)
    except Exception as exc:
        st.warning("The pending-critical view could not be read. The general alert query is shown below where available.")
        show_database_error(exc, "View query failed")

    all_alerts = frame_or_empty(store, sql["ALERTS"])
    section_heading("Alert history")
    show_table(all_alerts, height=420)
    st.caption("Acknowledgement updates are intentionally not exposed: the submitted project has no dedicated PL/SQL acknowledgement procedure, and the interface does not bypass database rules with direct UPDATE statements.")

