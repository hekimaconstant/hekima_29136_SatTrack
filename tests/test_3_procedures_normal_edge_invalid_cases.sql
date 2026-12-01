-- ============================================================================
-- Name: HEKIMA TOGEZE Constant
-- Student ID: 29136
-- Group: Tuesday B
-- Course: INSY 8311 - Database Development with PL/SQL
-- Project: Satellite Observation & Orbital Debris Tracking System
-- Script: tests/03_test_procedures.sql
-- Screenshot Evidence: screenshots/tests/03_test_procedures.png
-- Purpose: Tests prc_register_satellite, prc_ingest_conjunction_event,
--          prc_schedule_telemetry_pass, and prc_resolve_pass_conflict across
--          normal, boundary/edge, and invalid cases, then rolls back test data.
-- ============================================================================

ALTER SESSION SET CONTAINER = tue_29136_hekima_SatelliteTracking_db;
SET SERVEROUTPUT ON SIZE UNLIMITED;

SHOW CON_NAME;

DECLARE
    v_op_id          operators.operator_id%TYPE;
    v_station_1      ground_stations.station_id%TYPE;
    v_station_2      ground_stations.station_id%TYPE;
    v_sat_1          satellites.satellite_id%TYPE;
    v_sat_2          satellites.satellite_id%TYPE;
    v_io_status      satellites.operational_status%TYPE := NULL;
    v_conj_id        conjunction_events.conjunction_id%TYPE;
    v_risk_level     conjunction_events.risk_level%TYPE;
    v_pass_id_1      tracking_passes.pass_id%TYPE;
    v_pass_id_2      tracking_passes.pass_id%TYPE;
    v_sched_status   VARCHAR2(30);
    v_io_mode        VARCHAR2(30);
    v_cancelled_cnt  PLS_INTEGER;
    v_alert_cnt      PLS_INTEGER;

    v_t0             TIMESTAMP := TIMESTAMP '2026-12-20 06:00:00';
    v_t1             TIMESTAMP := TIMESTAMP '2026-12-20 06:15:00';
    v_t2             TIMESTAMP := TIMESTAMP '2026-12-20 06:30:00';

    PROCEDURE log_test (
        p_case     IN VARCHAR2,
        p_expected IN VARCHAR2,
        p_actual   IN VARCHAR2
    ) IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE(
            RPAD(p_case, 46) || ' | EXP: ' || RPAD(p_expected, 22) || ' | ACT: ' || p_actual
        );
    END log_test;
BEGIN
    DBMS_OUTPUT.PUT_LINE('=== PROCEDURE TEST SUITE (EXPECTED VS ACTUAL) ===');

    SELECT MIN(operator_id) INTO v_op_id     FROM operators WHERE status = 'ACTIVE';
    SELECT MIN(station_id)  INTO v_station_1 FROM ground_stations WHERE station_status = 'ONLINE';
    SELECT MAX(station_id)  INTO v_station_2 FROM ground_stations WHERE station_status = 'ONLINE';

    --  prc_register_satellite (Normal IN/OUT/IN OUT, Invalid LEO altitude)
    prc_register_satellite(
        p_norad_cat_id    => 998801,
        p_object_name     => 'TEST-SAT-ALPHA',
        p_object_type     => 'PAYLOAD',
        p_operator_id     => v_op_id,
        p_orbit_code      => 'LEO',
        p_launch_date     => DATE '2026-05-01',
        p_inclination_deg => 51.6,
        p_altitude_km     => 540,
        pio_status        => v_io_status,
        po_satellite_id   => v_sat_1
    );
    log_test('1A. Register Sat Normal (LEO 540 km)', 'OPERATIONAL + ID', v_io_status || ' (ID ' || v_sat_1 || ')');

    -- Register secondary debris object (NULL operator allowed)
    v_io_status := 'ACTIVE';
    prc_register_satellite(
        p_norad_cat_id    => 998802,
        p_object_name     => 'TEST-DEBRIS-BETA',
        p_object_type     => 'DEBRIS',
        p_operator_id     => NULL,
        p_orbit_code      => 'LEO',
        p_launch_date     => NULL,
        p_inclination_deg => 51.8,
        p_altitude_km     => 541,
        pio_status        => v_io_status,
        po_satellite_id   => v_sat_2
    );
    log_test('1B. Register Debris Edge (NULL Operator)', 'ACTIVE + ID', v_io_status || ' (ID ' || v_sat_2 || ')');

    BEGIN
        v_io_status := 'OPERATIONAL';
        prc_register_satellite(
            p_norad_cat_id    => 998803,
            p_object_name     => 'TEST-BAD-ALT',
            p_object_type     => 'PAYLOAD',
            p_operator_id     => v_op_id,
            p_orbit_code      => 'LEO',
            p_launch_date     => DATE '2026-05-01',
            p_inclination_deg => 45.0,
            p_altitude_km     => 35786,
            pio_status        => v_io_status,
            po_satellite_id   => v_pass_id_1
        );
        log_test('1C. Register Sat Invalid (35786 km in LEO)', 'ORA-20001 Rejected', 'UNEXPECTED PASS');
    EXCEPTION
        WHEN OTHERS THEN
            log_test('1C. Register Sat Invalid (35786 km in LEO)', 'ORA-20001 Rejected', 'ORA' || SQLCODE);
    END;

    -- prc_ingest_conjunction_event (Boundary 0.5 km CRITICAL + Auto Alert, Self-conjunction)
    prc_ingest_conjunction_event(
        p_primary_sat_id       => v_sat_1,
        p_secondary_sat_id     => v_sat_2,
        p_closest_approach_utc => TIMESTAMP '2026-12-20 05:30:00',
        p_miss_distance_km     => 0.5000,
        po_conjunction_id      => v_conj_id,
        po_risk_level          => v_risk_level
    );
    SELECT COUNT(*) INTO v_alert_cnt FROM conjunction_alerts WHERE conjunction_id = v_conj_id;
    log_test('2A. Ingest Conjunction Boundary (0.5000 km)', 'CRITICAL + 1 Alert', v_risk_level || ' + ' || v_alert_cnt || ' Alert');

    BEGIN
        prc_ingest_conjunction_event(
            p_primary_sat_id       => v_sat_1,
            p_secondary_sat_id     => v_sat_1,
            p_closest_approach_utc => TIMESTAMP '2026-12-20 05:45:00',
            p_miss_distance_km     => 1.2000,
            po_conjunction_id      => v_conj_id,
            po_risk_level          => v_risk_level
        );
        log_test('2B. Ingest Conjunction Invalid (Self-Sat)', 'ORA-20002 Rejected', 'UNEXPECTED PASS');
    EXCEPTION
        WHEN OTHERS THEN
            log_test('2B. Ingest Conjunction Invalid (Self-Sat)', 'ORA-20002 Rejected', 'ORA' || SQLCODE);
    END;

    -- prc_schedule_telemetry_pass (Normal booking, Boundary back-to-back, Conflict)
    prc_schedule_telemetry_pass(
        p_satellite_id      => v_sat_1,
        p_station_id        => v_station_1,
        p_pass_start_utc    => v_t0,
        p_pass_end_utc      => v_t1,
        p_max_elevation_deg => 68.5,
        p_signal_quality_db => 24.0,
        po_pass_id          => v_pass_id_1,
        po_schedule_status  => v_sched_status
    );
    log_test('3A. Schedule Pass Normal (06:00-06:15)', 'SCHEDULED', v_sched_status || ' (ID ' || v_pass_id_1 || ')');

    -- Boundary: Adjacent window starting at exact prior end time (06:15-06:30)
    prc_schedule_telemetry_pass(
        p_satellite_id      => v_sat_2,
        p_station_id        => v_station_1,
        p_pass_start_utc    => v_t1,
        p_pass_end_utc      => v_t2,
        p_max_elevation_deg => 42.0,
        p_signal_quality_db => 19.5,
        po_pass_id          => v_pass_id_2,
        po_schedule_status  => v_sched_status
    );
    log_test('3B. Schedule Pass Boundary (Adjacent 06:15)', 'SCHEDULED', v_sched_status || ' (ID ' || v_pass_id_2 || ')');

    -- Overlapping slot on same station should fail with -20005
    BEGIN
        prc_schedule_telemetry_pass(
            p_satellite_id      => v_sat_2,
            p_station_id        => v_station_1,
            p_pass_start_utc    => TIMESTAMP '2026-12-20 06:05:00',
            p_pass_end_utc      => TIMESTAMP '2026-12-20 06:12:00',
            p_max_elevation_deg => 75.0,
            po_pass_id          => v_pass_id_2,
            po_schedule_status  => v_sched_status
        );
        log_test('3C. Schedule Pass Invalid (Overlap)', 'ORA-20005 Rejected', 'UNEXPECTED PASS');
    EXCEPTION
        WHEN OTHERS THEN
            log_test('3C. Schedule Pass Invalid (Overlap)', 'ORA-20005 Rejected', 'ORA' || SQLCODE);
    END;

    -- prc_resolve_pass_conflict (OVERRIDE mode cancels overlapping pass)
    v_io_mode := 'OVERRIDE';
    prc_resolve_pass_conflict(
        p_satellite_id         => v_sat_2,
        p_primary_station_id   => v_station_1,
        p_alternate_station_id => v_station_2,
        p_pass_start_utc       => TIMESTAMP '2026-12-20 06:05:00',
        p_pass_end_utc         => TIMESTAMP '2026-12-20 06:12:00',
        p_max_elevation_deg    => 81.0,
        pio_resolution_mode    => v_io_mode,
        po_cancelled_count     => v_cancelled_cnt,
        po_new_pass_id         => v_pass_id_2
    );
    log_test('4A. Resolve Conflict OVERRIDE Mode', 'OVERRIDE_CONFIRMED (1)', v_io_mode || ' (' || v_cancelled_cnt || ')');

    -- Clean up synthetic test records so baseline data stays untouched
    ROLLBACK;
    DBMS_OUTPUT.PUT_LINE('Test data rolled back cleanly.');
END;
/