-- ============================================================================
-- Name: HEKIMA TOGEZE Constant
-- Student ID: 29136
-- Group: Tuesday B
-- Course: INSY 8311 - Database Development with PL/SQL
-- Project: Satellite Observation & Orbital Debris Tracking System
-- Script: 05_fn_get_station_pass_count.sql
-- Purpose: Lookup function returning total scheduled tracking passes at a
--          ground station within an optional UTC date range.
-- ============================================================================

ALTER SESSION SET CONTAINER = tue_29136_hekima_SatelliteTracking_db;

CREATE OR REPLACE FUNCTION fn_get_station_pass_count (
    p_station_id IN ground_stations.station_id%TYPE,
    p_from_utc   IN tracking_passes.pass_start_utc%TYPE DEFAULT NULL,
    p_to_utc     IN tracking_passes.pass_end_utc%TYPE   DEFAULT NULL
) RETURN NUMBER
IS
    v_station_exists PLS_INTEGER := 0;
    v_pass_count     NUMBER(10)  := 0;

    e_null_station   EXCEPTION;
    e_invalid_range  EXCEPTION;
BEGIN
    IF p_station_id IS NULL THEN
        RAISE e_null_station;
    END IF;

    IF p_from_utc IS NOT NULL AND p_to_utc IS NOT NULL AND p_to_utc < p_from_utc THEN
        RAISE e_invalid_range;
    END IF;

    -- Ensure the ground station exists before counting passes
    SELECT COUNT(*)
    INTO v_station_exists
    FROM ground_stations gs
    WHERE gs.station_id = p_station_id;

    IF v_station_exists = 0 THEN
        RAISE NO_DATA_FOUND;
    END IF;

    SELECT COUNT(*)
        INTO v_pass_count
    FROM tracking_passes tp
    WHERE tp.station_id = p_station_id
        AND (p_from_utc IS NULL OR tp.pass_start_utc >= p_from_utc)
        AND (p_to_utc   IS NULL OR tp.pass_end_utc   <= p_to_utc);

    RETURN v_pass_count;

EXCEPTION
    WHEN e_null_station THEN
        RAISE_APPLICATION_ERROR(
            -20004,
            'Ground station ID cannot be NULL.'
        );
        
    WHEN e_invalid_range THEN
        RAISE_APPLICATION_ERROR(
            -20006,
            'Invalid query range: p_to_utc cannot be earlier than p_from_utc.'
        );

    WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(
            -20004,
            'Ground station ID ' || p_station_id || ' was not found in GROUND_STATIONS.'
        );

    WHEN OTHERS THEN
        RAISE_APPLICATION_ERROR(
            -20099,
            'Unexpected error in fn_get_station_pass_count: ' || SQLERRM
        );

END fn_get_station_pass_count;
/

SHOW ERRORS FUNCTION fn_get_station_pass_count;