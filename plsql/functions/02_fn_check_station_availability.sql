-- ============================================================================
-- Name: HEKIMA TOGEZE Constant
-- Student ID: 29136
-- Group: Tuesday B
-- Course: INSY 8311 - Database Development with PL/SQL
-- Project: Satellite Observation & Orbital Debris Tracking System
-- Script: 02_fn_check_station_availability.sql
-- Purpose: Validation function checking whether a ground station is ONLINE
--          and has zero overlapping passes in [p_window_start, p_window_end).
--          Returns 'AVAILABLE', 'CONFLICT', or 'OFFLINE'.
-- ============================================================================

ALTER SESSION SET CONTAINER = tue_29136_hekima_SatelliteTracking_db;

CREATE OR REPLACE FUNCTION fn_check_station_availability (
    p_station_id   IN ground_stations.station_id%TYPE,
    p_window_start IN tracking_passes.pass_start_utc%TYPE,
    p_window_end   IN tracking_passes.pass_end_utc%TYPE
) RETURN VARCHAR2
IS
    v_station_status ground_stations.station_status%TYPE;
    v_overlap_count  PLS_INTEGER := 0;

    e_invalid_window EXCEPTION;
BEGIN
    -- Validate timestamp arguments
    IF p_station_id IS NULL OR p_window_start IS NULL OR p_window_end IS NULL
        OR p_window_end <= p_window_start THEN
        RAISE e_invalid_window;
    END IF;

    -- Confirm station exists and check operational readiness
    SELECT station_status
        INTO v_station_status
        FROM ground_stations
        WHERE station_id = p_station_id;

    IF v_station_status <> 'ONLINE' THEN
        RETURN 'OFFLINE';
    END IF;

    -- Standard interval overlap check: existing_start < new_end AND existing_end > new_start
    SELECT COUNT(*)
        INTO v_overlap_count
        FROM tracking_passes tp
    WHERE tp.station_id = p_station_id
        AND tp.pass_start_utc < p_window_end
        AND tp.pass_end_utc   > p_window_start;

    IF v_overlap_count > 0 THEN
        RETURN 'CONFLICT';
    ELSE
        RETURN 'AVAILABLE';
    END IF;

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(
            -20004,
            'Ground station ID ' || NVL(TO_CHAR(p_station_id), 'NULL') || ' does not exist.'
        );
    WHEN e_invalid_window THEN
        RAISE_APPLICATION_ERROR(
            -20006,
            'Invalid telemetry pass window: pass_end_utc must be strictly after pass_start_utc.'
        );
    WHEN OTHERS THEN
        RAISE_APPLICATION_ERROR(
            -20099,
            'Unexpected error in fn_check_station_availability: ' || SQLERRM
        );
END fn_check_station_availability;
/

SHOW ERRORS FUNCTION fn_check_station_availability;