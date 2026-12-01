-- Name: HEKIMA TOGEZE Constant
-- Student ID: 29136
-- Group: Tuesday B
-- Course: INSY 8311 - Database Development with PL/SQL
-- Project: Satellite Observation & Orbital Debris Tracking System
-- Script: an_02_lag_miss_distance_trend.sql
--
-- BUSINESS QUESTION:
--   For each tracked primary satellite, is its close-approach miss distance
--   shrinking (converging threat) or widening (diverging threat) compared to
--   its immediately preceding and next conjunction assessments?
--
-- WINDOW FUNCTIONS USED:
--   LAG(ce.miss_distance_km)  OVER (PARTITION BY ce.primary_sat_id ORDER BY ce.closest_approach_utc)
--   LEAD(ce.miss_distance_km) OVER (PARTITION BY ce.primary_sat_id ORDER BY ce.closest_approach_utc)
--
-- BUSINESS INTERPRETATION & DECISION SUPPORT:
--   A negative miss_distance_delta_km (current miss distance < previous miss
--   distance) flags a worsening encounter trajectory where orbital drift is
--   bringing objects closer together. SOC analysts escalate CONVERGING
--   satellites for immediate ground-station tracking updates.
-- ============================================================================


ALTER SESSION SET CONTAINER = tue_29136_hekima_SatelliteTracking_db;

SELECT s1.norad_cat_id,
    s1.object_name AS primary_satellite,
    ce.conjunction_id,
    TO_CHAR(ce.closest_approach_utc, 'YYYY-MM-DD HH24:MI:SS') AS tca_utc,
    ce.miss_distance_km AS current_miss_km,
    LAG(ce.miss_distance_km) OVER (
        PARTITION BY ce.primary_sat_id
        ORDER BY ce.closest_approach_utc
    ) AS prev_miss_km,

    ROUND(
        ce.miss_distance_km - LAG(ce.miss_distance_km) OVER (
            PARTITION BY ce.primary_sat_id
            ORDER BY ce.closest_approach_utc
        ), 4

    ) AS miss_distance_delta_km,
    LEAD(ce.miss_distance_km) OVER (
        PARTITION BY ce.primary_sat_id
        ORDER BY ce.closest_approach_utc
    ) AS next_miss_km,
    
    CASE
        WHEN LAG(ce.miss_distance_km) OVER (
                PARTITION BY ce.primary_sat_id
                ORDER BY ce.closest_approach_utc
            ) IS NULL THEN 'BASELINE_OBSERVATION'
        WHEN ce.miss_distance_km < LAG(ce.miss_distance_km) OVER (
                PARTITION BY ce.primary_sat_id
                ORDER BY ce.closest_approach_utc
            ) THEN 'CONVERGING_THREAT'
        ELSE 'DIVERGING_OR_STABLE'
    END AS trajectory_trend
    
FROM conjunction_events ce
JOIN satellites s1
ON s1.satellite_id = ce.primary_sat_id
ORDER BY s1.norad_cat_id, ce.closest_approach_utc;