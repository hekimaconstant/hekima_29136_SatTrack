-- Name: HEKIMA TOGEZE Constant
-- Student ID: 29136
-- Group: Tuesday B
-- Course: INSY 8311 - Database Development with PL/SQL
-- Project: Satellite Observation & Orbital Debris Tracking System
-- Script: 01_fn_calculate_risk_score.sql
-- Purpose: Calculation function computing normalized collision probability
--          (Pc) from miss distance (km) and orbital altitude (km).
-- ============================================================================

ALTER SESSION SET CONTAINER = tue_29136_hekima_SatelliteTracking_db;

CREATE OR REPLACE FUNCTION fn_calculate_risk_score (
    p_miss_distance_km IN conjunction_events.miss_distance_km%TYPE,
    p_altitude_km      IN satellites.altitude_km%TYPE DEFAULT 550
) RETURN conjunction_events.collision_probability%TYPE
IS
    
    -- Constants for physical risk modeling
    c_leo_ceiling_km   CONSTANT satellites.altitude_km%TYPE := 2000;
    c_max_prob         CONSTANT conjunction_events.collision_probability%TYPE := 0.99999999;

    -- Local anchored variables
    v_regime_factor    NUMBER(6,4) := 1.0000;
    v_raw_prob         NUMBER(14,10);
    v_final_prob       conjunction_events.collision_probability%TYPE;

    -- exceptions
    e_invalid_inputs   EXCEPTION;
BEGIN
    
    -- Validate physical bounds
    IF p_miss_distance_km IS NULL OR p_miss_distance_km < 0
        OR p_altitude_km IS NULL OR p_altitude_km <= 0 THEN
        RAISE e_invalid_inputs;
    END IF;

    -- Congested LEO shells (< 2,000 km) carry a 1.25x relative velocity risk weight
    IF p_altitude_km <= c_leo_ceiling_km THEN
        v_regime_factor := 1.2500;
    ELSE
        v_regime_factor := 1.0000;
    END IF;

    -- Inverse-quadratic attenuation model bounded to physical [0, 0.99999999]
    IF p_miss_distance_km = 0 THEN
        v_final_prob := c_max_prob;
    ELSE
        v_raw_prob := (0.0005 * v_regime_factor) / (1 + POWER(p_miss_distance_km, 2));
        v_final_prob := LEAST(c_max_prob, ROUND(v_raw_prob, 8));
    END IF;

    RETURN v_final_prob;

EXCEPTION
    WHEN e_invalid_inputs THEN
        RAISE_APPLICATION_ERROR(
            -20001,
            'Invalid orbital metrics: miss_distance_km must be >= 0 and altitude_km must be > 0.'
        );
    WHEN VALUE_ERROR THEN
        RAISE_APPLICATION_ERROR(
            -20001,
            'Numeric overflow while calculating conjunction risk score.'
        );
    WHEN OTHERS THEN
        RAISE_APPLICATION_ERROR(
            -20099,
            'Unexpected error in fn_calculate_risk_score: ' || SQLERRM
        );
END fn_calculate_risk_score;
/

SHOW ERRORS FUNCTION fn_calculate_risk_score;