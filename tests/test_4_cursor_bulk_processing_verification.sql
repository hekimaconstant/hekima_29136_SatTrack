-- Name: HEKIMA TOGEZE Constant
-- Student ID: 29136
-- Group: Tuesday B
-- Course: INSY 8311 - Database Development with PL/SQL
-- Project: Satellite Observation & Orbital Debris Tracking System
-- Script: tests/04_test_bulk_processing.sql
-- Screenshot Evidence: screenshots/tests/04_test_bulk_reclassify.png
-- Purpose: Verifies explicit cursor + BULK COLLECT + FORALL execution in
--          prc_bulk_reclassify_events (normal batch run, zero-match filter,
--          and invalid negative filter rejection).
-- ============================================================================



ALTER SESSION SET CONTAINER = tue_29136_hekima_SatelliteTracking_db;
SET SERVEROUTPUT ON SIZE UNLIMITED; 

SHOW CON_NAME;

DECLARE
    v_processed_cnt PLS_INTEGER;
    v_total_events  PLS_INTEGER;
BEGIN
    DBMS_OUTPUT.PUT_LINE('=== BULK PROCESSING TEST (prc_bulk_reclassify_events) ===');

    SELECT COUNT(*) INTO v_total_events FROM conjunction_events;
    DBMS_OUTPUT.PUT_LINE('Total rows in CONJUNCTION_EVENTS: ' || v_total_events);

    -- Normal Case: Reclassify all conjunction events with miss_distance_km >= 0
    prc_bulk_reclassify_events(
        p_min_miss_km      => 0,
        po_processed_count => v_processed_cnt
    );
    DBMS_OUTPUT.PUT_LINE(
        'Test 4A (Normal >= 0 km)      | EXP: ' || v_total_events ||
        ' rows | ACT: ' || v_processed_cnt || ' rows'
    );

    -- Edge Case: Filter threshold higher than any recorded miss distance
    prc_bulk_reclassify_events(
        p_min_miss_km      => 999999,
        po_processed_count => v_processed_cnt
    );
    DBMS_OUTPUT.PUT_LINE(
        'Test 4B (Edge >= 999999 km)  | EXP: 0 rows | ACT: ' || v_processed_cnt || ' rows'
    );

    -- Invalid Case: Negative miss-distance filter must raise -20001
    BEGIN
        prc_bulk_reclassify_events(
            p_min_miss_km      => -1,
            po_processed_count => v_processed_cnt
        );
        DBMS_OUTPUT.PUT_LINE('Test 4C (Invalid -1 km)       | EXP: ORA-20001 | ACT: UNEXPECTED PASS');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE(
                'Test 4C (Invalid -1 km)       | EXP: ORA-20001 | ACT: ORA' || SQLCODE || ' (' || SQLERRM || ')'
            );
    END;

    ROLLBACK;
END;
/