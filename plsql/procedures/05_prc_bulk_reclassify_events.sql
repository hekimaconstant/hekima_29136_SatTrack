-- Name: HEKIMA TOGEZE Constant
-- Student ID: 29136
-- Group: Tuesday B
-- Course: INSY 8311 - Database Development with PL/SQL
-- Project: Satellite Observation & Orbital Debris Tracking System
-- Script: 05_prc_bulk_reclassify_events.sql
-- Purpose: Demonstrates explicit cursor processing paired with BULK COLLECT
--          (LIMIT 100) and FORALL to batch-recalculate collision probabilities
--          and risk levels across conjunction events.
-- ============================================================================

ALTER SESSION SET CONTAINER = tue_29136_hekima_SatelliteTracking_db;

CREATE OR REPLACE PROCEDURE prc_bulk_reclassify_events (
    p_min_miss_km      IN  conjunction_events.miss_distance_km%TYPE DEFAULT 0,
    po_processed_count OUT PLS_INTEGER
)
IS
    c_batch_limit      CONSTANT PLS_INTEGER := 100;
    c_crit_miss_km     CONSTANT conjunction_events.miss_distance_km%TYPE := 0.5000;
    c_high_miss_km     CONSTANT conjunction_events.miss_distance_km%TYPE := 2.0000;
    c_med_miss_km      CONSTANT conjunction_events.miss_distance_km%TYPE := 10.0000;

    -- Explicit cursor joining conjunction events with primary satellite altitude
    CURSOR c_conjunctions IS
        SELECT ce.conjunction_id,
            ce.miss_distance_km,
            s.altitude_km
        FROM conjunction_events ce
        JOIN satellites s
            ON s.satellite_id = ce.primary_sat_id
        WHERE ce.miss_distance_km >= p_min_miss_km
        ORDER BY ce.conjunction_id;

    -- Associative array types for bulk operations
    TYPE t_id_tab   IS TABLE OF conjunction_events.conjunction_id%TYPE INDEX BY PLS_INTEGER;
    TYPE t_miss_tab IS TABLE OF conjunction_events.miss_distance_km%TYPE INDEX BY PLS_INTEGER;
    TYPE t_alt_tab  IS TABLE OF satellites.altitude_km%TYPE INDEX BY PLS_INTEGER;
    TYPE t_prob_tab IS TABLE OF conjunction_events.collision_probability%TYPE INDEX BY PLS_INTEGER;
    TYPE t_risk_tab IS TABLE OF conjunction_events.risk_level%TYPE INDEX BY PLS_INTEGER;

    v_ids    t_id_tab;
    v_misses t_miss_tab;
    v_alts   t_alt_tab;
    v_probs  t_prob_tab;
    v_risks  t_risk_tab;

    e_invalid_filter EXCEPTION;
BEGIN
    SAVEPOINT sp_bulk_reclassify;
    po_processed_count := 0;

    IF p_min_miss_km IS NULL OR p_min_miss_km < 0 THEN
        RAISE e_invalid_filter;
    END IF;

    OPEN c_conjunctions;
    LOOP
        FETCH c_conjunctions
            BULK COLLECT INTO v_ids, v_misses, v_alts
            LIMIT c_batch_limit;

        EXIT WHEN v_ids.COUNT = 0;

        -- Compute updated probability and severity tier in memory
        FOR i IN 1 .. v_ids.COUNT LOOP
            v_probs(i) := fn_calculate_risk_score(
                p_miss_distance_km => v_misses(i),
                p_altitude_km      => v_alts(i)
            );

            IF v_misses(i) <= c_crit_miss_km OR v_probs(i) >= 0.00040000 THEN
                v_risks(i) := 'CRITICAL';
            ELSIF v_misses(i) <= c_high_miss_km OR v_probs(i) >= 0.00010000 THEN
                v_risks(i) := 'HIGH';
            ELSIF v_misses(i) <= c_med_miss_km THEN
                v_risks(i) := 'MEDIUM';
            ELSE
                v_risks(i) := 'LOW';
            END IF;
        END LOOP;

        -- Single context switch batch UPDATE via FORALL
        FORALL i IN 1 .. v_ids.COUNT
            UPDATE conjunction_events
            SET collision_probability = v_probs(i),
                risk_level            = v_risks(i)
            WHERE conjunction_id        = v_ids(i);

        po_processed_count := po_processed_count + v_ids.COUNT;
    END LOOP;
    CLOSE c_conjunctions;

EXCEPTION
    WHEN e_invalid_filter THEN
        IF c_conjunctions%ISOPEN THEN
            CLOSE c_conjunctions;
        END IF;
        ROLLBACK TO sp_bulk_reclassify;
        RAISE_APPLICATION_ERROR(
            -20001,
            'Invalid filter parameter: p_min_miss_km must be >= 0.'
        );
    WHEN OTHERS THEN
        IF c_conjunctions%ISOPEN THEN
            CLOSE c_conjunctions;
        END IF;
        ROLLBACK TO sp_bulk_reclassify;
        RAISE_APPLICATION_ERROR(
            -20099,
            'Unexpected error in prc_bulk_reclassify_events: ' || SQLERRM
        );
END prc_bulk_reclassify_events;
/

SHOW ERRORS PROCEDURE prc_bulk_reclassify_events;