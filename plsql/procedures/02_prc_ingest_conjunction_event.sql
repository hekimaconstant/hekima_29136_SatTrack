-- ============================================================================
-- Name: HEKIMA TOGEZE Constant
-- Student ID: 29136
-- Group: Tuesday B
-- Course: INSY 8311 - Database Development with PL/SQL
-- Project: Satellite Observation & Orbital Debris Tracking System
-- Script: 02_prc_ingest_conjunction_event.sql
-- Purpose: Ingests close-approach telemetry into CONJUNCTION_EVENTS, computes
--          collision probability via fn_calculate_risk_score, classifies risk
--          severity, and atomically creates a PENDING alert in
--          CONJUNCTION_ALERTS when risk is HIGH or CRITICAL.
-- ============================================================================

ALTER SESSION SET CONTAINER = tue_29136_hekima_SatelliteTracking_db;

CREATE OR REPLACE PROCEDURE prc_ingest_conjunction_event (
    p_primary_sat_id       IN  conjunction_events.primary_sat_id%TYPE,
    p_secondary_sat_id     IN  conjunction_events.secondary_sat_id%TYPE,
    p_closest_approach_utc IN  conjunction_events.closest_approach_utc%TYPE,
    p_miss_distance_km     IN  conjunction_events.miss_distance_km%TYPE,
    po_conjunction_id      OUT conjunction_events.conjunction_id%TYPE,
    po_risk_level          OUT conjunction_events.risk_level%TYPE
)
IS
    -- Configurable miss-distance thresholds (km)
    c_crit_miss_km       CONSTANT conjunction_events.miss_distance_km%TYPE := 0.5000;
    c_high_miss_km       CONSTANT conjunction_events.miss_distance_km%TYPE := 2.0000;
    c_med_miss_km        CONSTANT conjunction_events.miss_distance_km%TYPE := 10.0000;

    v_primary_alt_km     satellites.altitude_km%TYPE;
    v_primary_op_id      satellites.operator_id%TYPE;
    v_secondary_exists   PLS_INTEGER := 0;
    v_collision_prob     conjunction_events.collision_probability%TYPE;

    e_self_conjunction   EXCEPTION;
    e_invalid_telemetry  EXCEPTION;
BEGIN
    SAVEPOINT sp_ingest_conjunction;

    IF p_primary_sat_id IS NULL OR p_secondary_sat_id IS NULL
       OR p_closest_approach_utc IS NULL
       OR p_miss_distance_km IS NULL OR p_miss_distance_km < 0 THEN
        RAISE e_invalid_telemetry;
    END IF;

    IF p_primary_sat_id = p_secondary_sat_id THEN
        RAISE e_self_conjunction;
    END IF;

    -- Fetch primary satellite altitude and owner operator
    BEGIN
        SELECT altitude_km, operator_id
          INTO v_primary_alt_km, v_primary_op_id
          FROM satellites
         WHERE satellite_id = p_primary_sat_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(
                -20003,
                'Primary satellite ID ' || p_primary_sat_id || ' was not found.'
            );
    END;

    -- Verify secondary object exists
    SELECT COUNT(*)
      INTO v_secondary_exists
      FROM satellites
     WHERE satellite_id = p_secondary_sat_id;

    IF v_secondary_exists = 0 THEN
        RAISE_APPLICATION_ERROR(
            -20003,
            'Secondary satellite/debris ID ' || p_secondary_sat_id || ' was not found.'
        );
    END IF;

    -- Compute collision probability using standalone calculation function
    v_collision_prob := fn_calculate_risk_score(
        p_miss_distance_km => p_miss_distance_km,
        p_altitude_km      => v_primary_alt_km
    );

    -- Classify operational risk tier
    IF p_miss_distance_km <= c_crit_miss_km OR v_collision_prob >= 0.00040000 THEN
        po_risk_level := 'CRITICAL';
    ELSIF p_miss_distance_km <= c_high_miss_km OR v_collision_prob >= 0.00010000 THEN
        po_risk_level := 'HIGH';
    ELSIF p_miss_distance_km <= c_med_miss_km THEN
        po_risk_level := 'MEDIUM';
    ELSE
        po_risk_level := 'LOW';
    END IF;

    -- Insert conjunction assessment record
    INSERT INTO conjunction_events (
        primary_sat_id,
        secondary_sat_id,
        closest_approach_utc,
        miss_distance_km,
        collision_probability,
        risk_level
    ) VALUES (
        p_primary_sat_id,
        p_secondary_sat_id,
        p_closest_approach_utc,
        p_miss_distance_km,
        v_collision_prob,
        po_risk_level
    )
    RETURNING conjunction_id INTO po_conjunction_id;

    -- Automatically dispatch operator alert for HIGH and CRITICAL conjunctions
    IF po_risk_level IN ('HIGH', 'CRITICAL') THEN
        INSERT INTO conjunction_alerts (
            conjunction_id,
            operator_id,
            ack_status
        ) VALUES (
            po_conjunction_id,
            v_primary_op_id,
            'PENDING'
        );
    END IF;

EXCEPTION
    WHEN e_self_conjunction THEN
        ROLLBACK TO sp_ingest_conjunction;
        RAISE_APPLICATION_ERROR(
            -20002,
            'Self-conjunction rejected: primary_sat_id and secondary_sat_id must be distinct.'
        );
    WHEN e_invalid_telemetry THEN
        ROLLBACK TO sp_ingest_conjunction;
        RAISE_APPLICATION_ERROR(
            -20001,
            'Invalid conjunction telemetry: miss_distance_km must be >= 0 and TCA timestamp is required.'
        );
    WHEN OTHERS THEN
        ROLLBACK TO sp_ingest_conjunction;
        RAISE_APPLICATION_ERROR(
            -20099,
            'Unexpected error in prc_ingest_conjunction_event: ' || SQLERRM
        );
END prc_ingest_conjunction_event;
/

SHOW ERRORS PROCEDURE prc_ingest_conjunction_event;