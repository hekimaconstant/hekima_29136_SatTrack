-- Name: HEKIMA TOGEZE Constant
-- Student ID: 29136
-- Group: Tuesday B
-- Course: INSY 8311 - Database Development with PL/SQL
-- Project: Satellite Observation & Orbital Debris Tracking System
-- Script: tests/02_test_functions.sql
-- Screenshot Evidence: screenshots/tests/02_test_functions.png
-- Purpose: Executes normal, boundary/edge-case, and invalid-input tests for
--          all 5 standalone functions and logs Expected vs. Actual outcomes.
-- ============================================================================

ALTER SESSION SET CONTAINER = tue_29136_hekima_SatelliteTracking_db;
SET SERVEROUTPUT ON SIZE UNLIMITED;

SHOW CON_NAME;

DECLARE
    v_sat_id        satellites.satellite_id%TYPE;
    v_station_id    ground_stations.station_id%TYPE;
    v_conj_id       conjunction_events.conjunction_id%TYPE;
    v_prob          conjunction_events.collision_probability%TYPE;
    v_avail         VARCHAR2(20);
    v_sat_status    VARCHAR2(20);
    v_severity      conjunction_events.risk_level%TYPE;
    v_pass_count    NUMBER;
    v_window_start  TIMESTAMP := TIMESTAMP '2026-12-15 10:00:00';
    v_window_end    TIMESTAMP := TIMESTAMP '2026-12-15 10:20:00';

    PROCEDURE log_test (
        p_case     IN VARCHAR2,
        p_expected IN VARCHAR2,
        p_actual   IN VARCHAR2
    ) IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE(
            RPAD(p_case, 44) || ' | EXP: ' || RPAD(p_expected, 22) || ' | ACT: ' || p_actual
        );
    END log_test;
BEGIN
    DBMS_OUTPUT.PUT_LINE('=== FUNCTION TEST SUITE (EXPECTED VS ACTUAL) ===');

    -- Fetch valid baseline IDs from populated tables
    SELECT MIN(satellite_id)   INTO v_sat_id     FROM satellites WHERE operational_status IN ('OPERATIONAL', 'ACTIVE');
    SELECT MIN(station_id)     INTO v_station_id FROM ground_stations WHERE station_status = 'ONLINE';
    SELECT MIN(conjunction_id) INTO v_conj_id    FROM conjunction_events;

    -- fn_calculate_risk_score (Normal, Edge = 0 km, Invalid < 0 km)
    v_prob := fn_calculate_risk_score(1.0000, 550);
    log_test('1A. Risk Score Normal (1 km, LEO)', '0.0003125', TO_CHAR(v_prob));

    v_prob := fn_calculate_risk_score(0.0000, 550);
    log_test('1B. Risk Score Edge (0 km direct hit)', '0.99999999', TO_CHAR(v_prob));

    BEGIN
        v_prob := fn_calculate_risk_score(-2.5, 550);
        log_test('1C. Risk Score Invalid (-2.5 km)', 'ORA-20001 Rejected', 'UNEXPECTED PASS');
    EXCEPTION
        WHEN OTHERS THEN
            log_test('1C. Risk Score Invalid (-2.5 km)', 'ORA-20001 Rejected', 'ORA' || SQLCODE);
    END;

    -- fn_check_station_availability (Normal free slot, Edge zero-length, Invalid ID)
    v_avail := fn_check_station_availability(v_station_id, v_window_start, v_window_end);
    log_test('2A. Station Avail Normal (Open Slot)', 'AVAILABLE', v_avail);

    BEGIN
        v_avail := fn_check_station_availability(v_station_id, v_window_start, v_window_start);
        log_test('2B. Station Avail Edge (Start = End)', 'ORA-20006 Rejected', 'UNEXPECTED PASS');
    EXCEPTION
        WHEN OTHERS THEN
            log_test('2B. Station Avail Edge (Start = End)', 'ORA-20006 Rejected', 'ORA' || SQLCODE);
    END;

    BEGIN
        v_avail := fn_check_station_availability(-999, v_window_start, v_window_end);
        log_test('2C. Station Avail Invalid (ID -999)', 'ORA-20004 Rejected', 'UNEXPECTED PASS');
    EXCEPTION
        WHEN OTHERS THEN
            log_test('2C. Station Avail Invalid (ID -999)', 'ORA-20004 Rejected', 'ORA' || SQLCODE);
    END;

    -- fn_validate_satellite_status (Normal active sat, Invalid NULL/missing)
    v_sat_status := fn_validate_satellite_status(v_sat_id);
    log_test('3A. Sat Status Normal (Active Sat)', 'VALID', v_sat_status);

    BEGIN
        v_sat_status := fn_validate_satellite_status(-999);
        log_test('3B. Sat Status Invalid (ID -999)', 'ORA-20003 Rejected', 'UNEXPECTED PASS');
    EXCEPTION
        WHEN OTHERS THEN
            log_test('3B. Sat Status Invalid (ID -999)', 'ORA-20003 Rejected', 'ORA' || SQLCODE);
    END;

    -- fn_get_event_severity (Normal lookup, Invalid ID)
    v_severity := fn_get_event_severity(v_conj_id);
    log_test('4A. Event Severity Normal (Existing ID)', 'LOW/MED/HIGH/CRIT', v_severity);

    BEGIN
        v_severity := fn_get_event_severity(-999);
        log_test('4B. Event Severity Invalid (ID -999)', 'ORA-20001 Rejected', 'UNEXPECTED PASS');
    EXCEPTION
        WHEN OTHERS THEN
            log_test('4B. Event Severity Invalid (ID -999)', 'ORA-20001 Rejected', 'ORA' || SQLCODE);
    END;

    --fn_get_station_pass_count (Normal full count, Invalid reversed range)
    v_pass_count := fn_get_station_pass_count(v_station_id);
    log_test('5A. Station Pass Count Normal', '>= 0 Integer', TO_CHAR(v_pass_count));

    BEGIN
        v_pass_count := fn_get_station_pass_count(v_station_id, v_window_end, v_window_start);
        log_test('5B. Station Pass Count Invalid Range', 'ORA-20006 Rejected', 'UNEXPECTED PASS');
    EXCEPTION
        WHEN OTHERS THEN
            log_test('5B. Station Pass Count Invalid Range', 'ORA-20006 Rejected', 'ORA' || SQLCODE);
    END;
END;
/