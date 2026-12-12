from __future__ import annotations

from typing import Any

import streamlit as st

from database import OracleStore
from ui_helpers import frame_or_empty, kpi, section_heading, show_table

def page_database_health(store: OracleStore, sql: dict[str, Any]) -> None:
    st.markdown('<div class="eyebrow">SCHEMA / OBJECT VALIDATION</div>', unsafe_allow_html=True)
    st.title("Database health")
    
    st.caption("Oracle session identity, object compilation status and stored compilation errors.")
    session = frame_or_empty(store, sql["SESSION_INFO"])
    if not session.empty:
        row = session.iloc[0]
        a, b, c = st.columns(3)
        with a:
            kpi("SESSION USER", str(row.get("SESSION_USER", "-")), "connected principal")
        with b:
            kpi("DATABASE NAME", str(row.get("DB_NAME", "-")), "database")
        with c:
            kpi("CONTAINER", str(row.get("CON_NAME", "-")), "PDB")

    objects = frame_or_empty(store, sql["OBJECT_STATUS"], {"schema_owner": store.schema})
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

    errors = frame_or_empty(store, sql["OBJECT_ERRORS"], {"schema_owner": store.schema})
    section_heading("Compilation errors", "ALL_ERRORS for this schema. A valid package specification does not imply that its package body is valid.")
    show_table(errors, height=250)

    st.markdown('<div class="section-rule"></div>', unsafe_allow_html=True)
    st.markdown("**Project review note**")
    st.write(
        "The submitted source archive contains only one package SQL file, and that file creates a PACKAGE BODY despite being named as the specification. "
        "The included compilation screenshot shows PKG_CONJUNCTION_OPS as VALID and PKG_CONJUNCTION_OPS body as INVALID. "
        "Reconcile the source files and recompile the body before relying on that package in a live demo."
    )

