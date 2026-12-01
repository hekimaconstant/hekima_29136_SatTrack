-- Name: HEKIMA TOGEZE Constant
-- Student ID: 29136
-- Group: Tuesday B
-- Course: INSY 8311 - Database Development with PL/SQL
-- Project: Satellite Observation & Orbital Debris Tracking System
-- Script: tests/05_test_transaction_rollback.sql
-- Screenshot Evidence: screenshots/tests/05_test_rollback.png
-- Purpose: Proves atomicity (Testing Question 5): when a multi-step
--          conjunction + emergency telemetry pass transaction fails partway
--          through, ROLLBACK restores CONJUNCTION_EVENTS, CONJUNCTION_ALERTS,
--          and TRACKING_PASSES to their exact pre-transaction state.
-- ============================================================================


ALTER SESSION SET CONTAINER = tue_29136_hekima_SatelliteTracking_db;
SET SERVEROUTPUT ON SIZE UNLIMITED;

SHOW CON_NAME;

DECLARE
    v_events_before  PLS_INTEGER;
    v_alerts_before  PLS_INTEGER;
    v_passes_before  PLS_INTEGER;

    v_events_after   PLS_INTEGER;
    v_alerts_after   PLS_INTEGER;
    v_passes_after   PLS_INTEGER;

    v_sat_1          satellites.satellite_id%TYPE;
    v_sat_2          satellites.satellite_id%TYPE;
    v_station_id     ground_stations.station_id%TYPE;

    v_conj_id        conjunction_events.conjunction_id%TYPE;
    v_risk_level     conjunction_events.risk_level%TYPE;
    v_pass_id        tracking_passes.pass_id%TYPE;
    v_sched_status   VARCHAR2(30);
BEGIN
    DBMS_OUTPUT.PUT_LINE('=== PARTIAL TRANSACTION ROLLBACK VERIFICATION ===');

    -- Record baseline row counts before transaction starts
    SELECT COUNT(*) INTO v_events_before FROM conjunction_events;
    SELECT COUNT(*) INTO v_alerts_before FROM conjunction_alerts;
    SELECT COUNT(*) INTO v_passes_before FROM tracking_passes;

    DBMS_OUTPUT.PUT_LINE(
        'BEFORE TX -> CONJUNCTION_EVENTS: ' || v_events_before ||
        ', CONJUNCTION_ALERTS: ' || v_alerts_before ||
        ', TRACKING_PASSES: ' || v_passes_before
    );

    SELECT MIN(satellite_id) INTO v_sat_1      FROM satellites WHERE operational_status IN ('OPERATIONAL', 'ACTIVE');
    SELECT MAX(satellite_id) INTO v_sat_2      FROM satellites WHERE operational_status IN ('OPERATIONAL', 'ACTIVE') AND satellite_id <> v_sat_1;
    SELECT MIN(station_id)   INTO v_station_id FROM ground_stations WHERE station_status = 'ONLINE';

    -- Execute compound unit of work inside a SAVEPOINT
    SAVEPOINT sp_compound_workflow;

    BEGIN
        -- Step 1 (Succeeds): Ingest a CRITICAL conjunction event + alert
        pkg_conjunction_ops.prc_ingest_conjunction_event(
            p_primary_sat_id       => v_sat_1,
            p_secondary_sat_id     => v_sat_2,
            p_closest_approach_utc => TIMESTAMP '2026-12-25 12:00:00',
            p_miss_distance_km     => 0.1500,
            po_conjunction_id      => v_conj_id,
            po_risk_level          => v_risk_level
        );
        DBMS_OUTPUT.PUT_LINE('Step 1 succeeded: Created Conjunction ID ' || v_conj_id || ' (' || v_risk_level || ') + Alert.');

        -- Step 2 (Fails intentionally): Invalid elevation angle (135 deg > 90 deg)
        pkg_conjunction_ops.prc_schedule_telemetry_pass(
            p_satellite_id      => v_sat_1,
            p_station_id        => v_station_id,
            p_pass_start_utc    => TIMESTAMP '2026-12-25 11:30:00',
            p_pass_end_utc      => TIMESTAMP '2026-12-25 11:45:00',
            p_max_elevation_deg => 135.0,
            po_pass_id          => v_pass_id,
            po_schedule_status  => v_sched_status
        );
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('Step 2 failed as expected: ' || SQLERRM);
            ROLLBACK TO sp_compound_workflow;
            DBMS_OUTPUT.PUT_LINE('Executed ROLLBACK TO sp_compound_workflow (undoing Step 1 + Step 2).');
    END;

    -- Verify counts after rollback match baseline counts identically
    SELECT COUNT(*) INTO v_events_after FROM conjunction_events;
    SELECT COUNT(*) INTO v_alerts_after FROM conjunction_alerts;
    SELECT COUNT(*) INTO v_passes_after FROM tracking_passes;

    DBMS_OUTPUT.PUT_LINE(
        'AFTER  TX -> CONJUNCTION_EVENTS: ' || v_events_after ||
        ', CONJUNCTION_ALERTS: ' || v_alerts_after ||
        ', TRACKING_PASSES: ' || v_passes_after
    );

    IF v_events_before = v_events_after
        AND v_alerts_before = v_alerts_after
        AND v_passes_before = v_passes_after THEN
        DBMS_OUTPUT.PUT_LINE('RESULT: PASS - Database state remained 100% unchanged after partial failure.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('RESULT: FAIL - Partial changes were not rolled back!');
    END IF;
END;
/