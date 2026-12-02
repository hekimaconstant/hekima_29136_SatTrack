-- Name: HEKIMA TOGEZE Constant
-- Student ID: 29136
-- Group: Tuesday B
-- Course: INSY 8311 - Database Development with PL/SQL
-- Project: Satellite Observation & Orbital Debris Tracking System
-- Target PDB: tue_29136_hekima_SatelliteTracking_db
-- Script: 01_run_sql_trace_transactions.sql

-- Purpose: Generates two distinct SQL Trace (.trc) files for TKPROF formatting
--          and comparison:
--          - Transaction A (sat_tx1_single): Single-row conjunction ingestion +
--            alert creation + trigger evaluation.
--          - Transaction B (sat_tx2_bulk): Batch bulk reclassification using
--            explicit cursor + BULK COLLECT + FORALL.
-- ============================================================================



ALTER SESSION SET CONTAINER = tue_29136_hekima_SatelliteTracking_db;
SET SERVEROUTPUT ON SIZE UNLIMITED;
SHOW CON_NAME;

-- Display diagnostic trace directory
SELECT value AS trace_directory
    FROM v$diag_info
    WHERE name = 'Diag Trace';


-- TRANSACTION 1: Single-Row Conjunction Event Ingestion + Alert Dispatch
ALTER SESSION SET TRACEFILE_IDENTIFIER = 'sat_tx1_single';
ALTER SESSION SET SQL_TRACE = TRUE;

DECLARE
    v_sat_1      satellites.satellite_id%TYPE;
    v_sat_2      satellites.satellite_id%TYPE;
    v_conj_id    conjunction_events.conjunction_id%TYPE;
    v_risk_level conjunction_events.risk_level%TYPE;
BEGIN

    -- Simulate Saturday so trigger logs ALLOWED and permits transaction
    pkg_audit_context.prc_set_simulated_date(DATE '2026-12-05');

    SELECT MIN(satellite_id) INTO v_sat_1 FROM satellites;
    SELECT MAX(satellite_id) INTO v_sat_2 FROM satellites WHERE satellite_id <> v_sat_1;

    pkg_conjunction_ops.prc_ingest_conjunction_event(
        p_primary_sat_id       => v_sat_1,
        p_secondary_sat_id     => v_sat_2,
        p_closest_approach_utc => TIMESTAMP '2026-12-10 14:30:00',
        p_miss_distance_km     => 0.3500,
        po_conjunction_id      => v_conj_id,
        po_risk_level          => v_risk_level
    );

    ROLLBACK;
    pkg_audit_context.prc_set_simulated_date(NULL);
END;
/

ALTER SESSION SET SQL_TRACE = FALSE;


-- TRANSACTION 2: Batch Bulk Reclassification
ALTER SESSION SET TRACEFILE_IDENTIFIER = 'sat_tx2_bulk';
ALTER SESSION SET SQL_TRACE = TRUE;

DECLARE
    v_processed PLS_INTEGER;
BEGIN
    pkg_audit_context.prc_set_simulated_date(DATE '2026-12-05');

    pkg_conjunction_ops.prc_bulk_reclassify_events(
        p_min_miss_km      => 0,
        po_processed_count => v_processed
    );

    DBMS_OUTPUT.PUT_LINE('Bulk reclassified rows: ' || v_processed);
    ROLLBACK;
    pkg_audit_context.prc_set_simulated_date(NULL);
END;
/

ALTER SESSION SET SQL_TRACE = FALSE;