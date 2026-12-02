-- Name: HEKIMA TOGEZE Constant
-- Student ID: 29136
-- Group: Tuesday B
-- Course: INSY 8311 - Database Development with PL/SQL
-- Project: Satellite Observation & Orbital Debris Tracking System
-- Target PDB: tue_29136_hekima_SatelliteTracking_db
-- Script: plsql/triggers/05_test_phase6_all_cases.sql

-- Purpose: Executes all 8 required Phase VI test cases and prints clear
--          evidence for screenshots:
--          1. INSERT, UPDATE, DELETE on weekday -> DENIED
--          2. INSERT on weekend -> ALLOWED
--          3. INSERT on upcoming-month holiday -> DENIED
--          4. Audit log captures every ALLOWED & DENIED attempt with user
--          5. Clear error message displayed to user
--          6. SQL injection attempt -> BLOCKED
--          7. Unauthorized privilege test (run separately as sat_viewer_user)
-- ============================================================================




ALTER SESSION SET CONTAINER = tue_29136_hekima_SatelliteTracking_db;
SET SERVEROUTPUT ON SIZE UNLIMITED;
SHOW CON_NAME;

DECLARE
    v_sat_1     satellites.satellite_id%TYPE;
    v_sat_2     satellites.satellite_id%TYPE;
    v_station   ground_stations.station_id%TYPE;
    v_cnt       NUMBER;
BEGIN
    SELECT MIN(satellite_id) INTO v_sat_1   FROM satellites;
    SELECT MAX(satellite_id) INTO v_sat_2   FROM satellites WHERE satellite_id <> v_sat_1;
    SELECT MIN(station_id)   INTO v_station FROM ground_stations;

    DBMS_OUTPUT.PUT_LINE('=== TEST 1: WEEKDAY INSERT / UPDATE / DELETE DENIED (2026-12-01 Tuesday) ===');
    pkg_audit_context.prc_set_simulated_date(DATE '2026-12-01');

    BEGIN
        INSERT INTO tracking_passes (satellite_id, station_id, pass_start_utc, pass_end_utc, max_elevation_deg)
        VALUES (v_sat_1, v_station, TIMESTAMP '2026-12-12 08:00:00', TIMESTAMP '2026-12-12 08:15:00', 55);
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('Weekday INSERT blocked -> ' || SQLERRM);
    END;

    BEGIN
        UPDATE conjunction_events SET miss_distance_km = miss_distance_km WHERE ROWNUM = 1;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('Weekday UPDATE blocked -> ' || SQLERRM);
    END;

    BEGIN
        DELETE FROM satellites WHERE satellite_id = -999999;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('Weekday DELETE blocked -> ' || SQLERRM);
    END;

    DBMS_OUTPUT.PUT_LINE('=== TEST 2: WEEKEND INSERT ALLOWED (2026-12-05 Saturday) ===');
    pkg_audit_context.prc_set_simulated_date(DATE '2026-12-05');

    INSERT INTO tracking_passes (satellite_id, station_id, pass_start_utc, pass_end_utc, max_elevation_deg)
    VALUES (v_sat_1, v_station, TIMESTAMP '2026-12-12 09:00:00', TIMESTAMP '2026-12-12 09:15:00', 60);
    DBMS_OUTPUT.PUT_LINE('Weekend INSERT succeeded cleanly (1 row inserted).');
    ROLLBACK;

    DBMS_OUTPUT.PUT_LINE('=== TEST 3: UPCOMING-MONTH HOLIDAY DENIED ===');
    



    -- Clean up temporary test holiday and reset date override
    DELETE FROM holidays WHERE holiday_date = DATE '2027-01-02' AND holiday_name LIKE '%Saturday Test%';
    COMMIT;
    pkg_audit_context.prc_set_simulated_date(NULL);

    DBMS_OUTPUT.PUT_LINE('=== TEST 6: SQL INJECTION ATTEMPT BLOCKED ===');
    BEGIN
        prc_safe_satellite_search(''' OR ''1''=''1', v_cnt);
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('SQLi payload blocked -> ' || SQLERRM);
    END;
END;

-- Inspect recorded audit log entries from the tests above
SELECT audit_id, db_user, target_table, dml_operation, action_result, reason_message
FROM dml_audit_log
ORDER BY audit_id DESC
FETCH FIRST 10 ROWS ONLY;