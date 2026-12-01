-- ============================================================================
-- Name: HEKIMA TOGEZE Constant
-- Student ID: 29136
-- Group: Tuesday B
-- Course: INSY 8311 - Database Development with PL/SQL
-- Project: Satellite Observation & Orbital Debris Tracking System
-- Script: 03_fn_validate_satellite_status.sql
-- Purpose: Validation function verifying that a satellite exists, is in an
--          active tracking state, and has an altitude consistent with its
--          assigned ORBIT_TYPES envelope. Returns 'VALID' or 'INACTIVE'.
-- ============================================================================

ALTER SESSION SET CONTAINER = tue_29136_hekima_SatelliteTracking_db;

CREATE OR REPLACE FUNCTION fn_validate_satellite_status (
    p_satellite_id IN satellites.satellite_id%TYPE
) RETURN VARCHAR2
IS
    v_status      satellites.operational_status%TYPE;
    v_altitude_km satellites.altitude_km%TYPE;
    v_min_alt_km  orbit_types.min_altitude_km%TYPE;
    v_max_alt_km  orbit_types.max_altitude_km%TYPE;

    e_null_id     EXCEPTION;
    e_orbit_drift EXCEPTION;
BEGIN
    IF p_satellite_id IS NULL THEN
        RAISE e_null_id;
    END IF;

    SELECT s.operational_status,
        s.altitude_km,
        ot.min_altitude_km,
        ot.max_altitude_km
    INTO v_status,
        v_altitude_km,
        v_min_alt_km,
        v_max_alt_km
    FROM satellites s
    JOIN orbit_types ot
    ON ot.orbit_type_id = s.orbit_type_id
    WHERE s.satellite_id = p_satellite_id;

    -- Check whether object is retired or decaying
    IF v_status NOT IN ('OPERATIONAL', 'ACTIVE') THEN
        RETURN 'INACTIVE';
    END IF;

    -- Ensure current altitude sits within its registered orbital regime
    IF v_altitude_km < v_min_alt_km OR v_altitude_km > v_max_alt_km THEN
        RAISE e_orbit_drift;
    END IF;

    RETURN 'VALID';

EXCEPTION
    WHEN e_null_id THEN
        RAISE_APPLICATION_ERROR(
            -20001,
            'Satellite ID cannot be NULL.'
        );
    WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(
            -20003,
            'Satellite ID ' || p_satellite_id || ' was not found in SATELLITES.'
        );
    WHEN e_orbit_drift THEN
        RAISE_APPLICATION_ERROR(
            -20001,
            'Satellite ID ' || p_satellite_id || ' altitude (' || v_altitude_km ||
            ' km) falls outside its assigned orbital regime (' || v_min_alt_km ||
            '-' || v_max_alt_km || ' km).'
        );
    WHEN OTHERS THEN
        RAISE_APPLICATION_ERROR(
            -20099,
            'Unexpected error in fn_validate_satellite_status: ' || SQLERRM
        );
END fn_validate_satellite_status;
/

SHOW ERRORS FUNCTION fn_validate_satellite_status;