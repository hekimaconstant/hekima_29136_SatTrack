-- Name: HEKIMA TOGEZE Constant
-- Student ID: 29136
-- Group: Tuesday B
-- Course: INSY 8311 - Database Development with PL/SQL
-- Project: Satellite Observation & Orbital Debris Tracking System
-- Script: an_01_rank_high_risk_conjunctions.sql

-- BUSINESS QUESTION:
--   Within each orbital regime (LEO, SSO, MEO, GEO), which conjunction events
--   rank highest in collision probability and closest miss distance, and how
--   do ties affect threat prioritization for SOC analysts?

-- WINDOW FUNCTIONS USED:
--   DENSE_RANK() OVER (PARTITION BY orbit_code ORDER BY collision_probability DESC, miss_distance_km ASC)
--   RANK()       OVER (PARTITION BY orbit_code ORDER BY collision_probability DESC, miss_distance_km ASC)
-- BUSINESS INTERPRETATION & DECISION SUPPORT:
--   Identifies the top-ranked conjunction threats per orbital shell without
--   skipping priority tiers when two events share identical probability scores
--   (via DENSE_RANK). SOC analysts use Rank 1-3 rows in LEO to prioritize
--   immediate avoidance maneuver planning and emergency telemetry passes.
-- ============================================================================

ALTER SESSION SET CONTAINER = tue_29136_hekima_SatelliteTracking_db;

SELECT ot.orbit_code,
        ce.conjunction_id,
        s1.norad_cat_id            AS primary_norad_id,
        s1.object_name             AS primary_satellite,
        s2.object_name             AS secondary_object,
        TO_CHAR(ce.closest_approach_utc, 'YYYY-MM-DD HH24:MI:SS') AS tca_utc,
        ce.miss_distance_km,
        ce.collision_probability,
        ce.risk_level,
        DENSE_RANK() OVER (
            PARTITION BY ot.orbit_code
            ORDER BY ce.collision_probability DESC, ce.miss_distance_km ASC
        ) AS regime_dense_rank,
        RANK() OVER (
            PARTITION BY ot.orbit_code
            ORDER BY ce.collision_probability DESC, ce.miss_distance_km ASC
        ) AS regime_standard_rank
FROM conjunction_events ce
JOIN satellites s1
    ON s1.satellite_id = ce.primary_sat_id
JOIN satellites s2
    ON s2.satellite_id = ce.secondary_sat_id
JOIN orbit_types ot
    ON ot.orbit_type_id = s1.orbit_type_id
ORDER BY ot.orbit_code, regime_dense_rank, ce.conjunction_id;