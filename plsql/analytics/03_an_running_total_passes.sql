-- Name: HEKIMA TOGEZE Constant
-- Student ID: 29136
-- Group: Tuesday B
-- Course: INSY 8311 - Database Development with PL/SQL
-- Project: Satellite Observation & Orbital Debris Tracking System
-- Script: an_03_running_total_passes.sql
--
-- BUSINESS QUESTION:
--   How does cumulative telemetry pass volume and total antenna contact time
--   build up chronologically at each ground station, and what share of its
--   total workload does each pass represent?
--
-- WINDOW FUNCTIONS USED:
--   COUNT(*) OVER (PARTITION BY gs.station_id ORDER BY tp.pass_start_utc
--                  ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW)
--   SUM(duration_mins) OVER (PARTITION BY gs.station_id ORDER BY tp.pass_start_utc
--                            ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW)
--   SUM(duration_mins) OVER (PARTITION BY gs.station_id)
--
-- BUSINESS INTERPRETATION & DECISION SUPPORT:
--   Reveals cumulative antenna utilization curves per station. Ground Station
--   Administrators use the running contact minutes to schedule preventative
--   antenna maintenance during low-slope windows and balance pass demand
--   across stations.
-- ============================================================================

ALTER SESSION SET CONTAINER = tue_29136_hekima_SatelliteTracking_db;

WITH pass_durations AS (
    SELECT tp.pass_id,
        gs.station_id,
        gs.station_code,
        gs.station_name,
        s.object_name AS satellite_name,
        tp.pass_start_utc,
        tp.pass_end_utc,
        ROUND(
            (CAST(tp.pass_end_utc AS DATE) - CAST(tp.pass_start_utc AS DATE)) * 1440,
            2
        ) AS duration_mins

    FROM tracking_passes tp
    JOIN ground_stations gs
    ON gs.station_id = tp.station_id
    JOIN satellites s
    ON s.satellite_id = tp.satellite_id
)

SELECT station_code,
    station_name,
    pass_id,
    satellite_name,
    TO_CHAR(pass_start_utc, 'YYYY-MM-DD HH24:MI:SS') AS pass_start_utc,
    duration_mins,
    COUNT(*) OVER (
        PARTITION BY station_id
        ORDER BY pass_start_utc
        ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
    ) AS cumulative_pass_count,
    SUM(duration_mins) OVER (
        PARTITION BY station_id
        ORDER BY pass_start_utc
        ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
    ) AS running_contact_mins,
    ROUND(
        100 * duration_mins / NULLIF(SUM(duration_mins) OVER (PARTITION BY station_id), 0),
        2
    ) AS pct_of_station_time
FROM pass_durations
ORDER BY station_code, pass_start_utc;