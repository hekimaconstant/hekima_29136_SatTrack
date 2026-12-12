from __future__ import annotations

import html
from typing import Any

import streamlit as st

from database import OracleStore
from ui_helpers import frame_or_empty, section_heading, show_database_error, show_table

def page_audit(store: OracleStore, sql: dict[str, Any]) -> None:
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

    summary = frame_or_empty(store, sql["AUDIT_SUMMARY"])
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
        sql["AUDIT_LOG"],
        {"action_result": None if result_filter == "All" else result_filter,
        "target_table": None if table_filter == "All" else table_filter},
    )
    show_table(log, height=430)

    st.markdown('<div class="section-rule"></div>', unsafe_allow_html=True)
    section_heading("Public holidays", "Dates stored in HOLIDAYS. The date-checking function should be verified against the rule defect identified in the project review.")
    
    holidays = frame_or_empty(store, sql["HOLIDAYS"])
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
                search_term = term.strip()

                # Execute the PL/SQL procedure
                count = int(store.call_safe_search(search_term) or 0)

                st.success(
                    f"The PL/SQL procedure accepted the search "
                    f"and found {count:,} matching record(s)."
                )

                # Retrieve the actual matching records
                results = store.query(
                    sql["SAFE_SATELLITE_SEARCH_RESULTS"],
                    {"search_term": f"%{search_term.upper()}%"},
                )

                if results.empty:
                    st.info("No matching satellite records were found.")
                else:
                    st.caption(
                        f"Showing {len(results):,} of {count:,} matching records."
                    )

                    show_table(results, height=430)

                    if count > len(results):
                        st.caption(
                            "The display is limited to the first 500 matching records."
                        )

            except Exception as exc:
                show_database_error(
                    exc,
                    "The PL/SQL search or result query failed"
                )