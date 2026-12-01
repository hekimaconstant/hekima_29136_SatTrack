-- ============================================================================
-- Name: HEKIMA TOGEZE Constant
-- Student ID: 29136
-- Group: Tuesday B
-- Course: INSY 8311 - Database Development with PL/SQL
-- Project: Satellite Observation & Orbital Debris Tracking System
-- Script: 04_fn_get_event_severity.sql
-- Purpose: Lookup function retrieving the current risk_level ('LOW', 'MEDIUM',
--          'HIGH', 'CRITICAL') for a given conjunction event ID.
-- ============================================================================

ALTER SESSION SET CONTAINER = tue_29136_hekima_SatelliteTracking_db;

CREATE OR REPLACE FUNCTION fn_get_event_severity (
    p_conjunction_id IN conjunction_events.conjunction_id%TYPE
) RETURN conjunction_events.risk_level%TYPE
IS
    v_risk_level conjunction_events.risk_level%TYPE;
    e_null_id    EXCEPTION;
BEGIN
    IF p_conjunction_id IS NULL THEN
        RAISE e_null_id;
    END IF;

    SELECT ce.risk_level
    INTO v_risk_level
    FROM conjunction_events ce
    WHERE ce.conjunction_id = p_conjunction_id;

    RETURN v_risk_level;

EXCEPTION
    WHEN e_null_id THEN
        RAISE_APPLICATION_ERROR(
            -20001,
            'Conjunction ID cannot be NULL.'
        );
    WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(
            -20001,
            'Conjunction Event ID ' || p_conjunction_id || ' does not exist.'
        );
    WHEN TOO_MANY_ROWS THEN
        RAISE_APPLICATION_ERROR(
            -20099,
            'Data integrity error: duplicate conjunction_id ' || p_conjunction_id || ' detected.'
        );
    WHEN OTHERS THEN
        RAISE_APPLICATION_ERROR(
            -20099,
            'Unexpected error in fn_get_event_severity: ' || SQLERRM
        );
END fn_get_event_severity;
/

SHOW ERRORS FUNCTION fn_get_event_severity;