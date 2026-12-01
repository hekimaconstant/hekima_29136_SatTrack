-- Name: HEKIMA TOGEZE Constant
-- Student ID: 29136
-- Group: Tuesday B
-- Course: INSY 8311 - Database Development with PL/SQL
-- Project: Satellite Observation & Orbital Debris Tracking System
-- Script: an_04_station_pass_turnaround.sql
--
-- BUSINESS QUESTION:
--   In what chronological sequence are passes executed at each ground station,
--   and how many minutes of antenna slew/repositioning turnaround gap exist
--   between consecutive passes?
--
-- WINDOW FUNCTIONS USED:
--   ROW_NUMBER() OVER (PARTITION BY gs.station_id ORDER BY tp.pass_start_utc)
--   LAG(tp.pass_end_utc) OVER (PARTITION BY gs.station_id ORDER BY tp.pass_start_utc)
--
-- BUSINESS INTERPRETATION & DECISION SUPPORT:
--   Highlights back-to-back tracking passes with < 5 minutes of turnaround
--   buffer where mechanical antenna slewing between different orbital
--   inclinations risks signal acquisition loss, guiding administrators to
--   re-route or stagger tight schedules.
-- ============================================================================

ALTER SESSION SET CONTAINER = tue_29136_hekima_SatelliteTracking_db;

SELECT gs.station_code,
    gs.station_name,
    ROW_NUMBER() OVER (
        PARTITION BY gs.station_id
        ORDER BY tp.pass_start_utc
    ) AS station_pass_seq,
    tp.pass_id,
    s.object_name AS satellite_name,
    TO_CHAR(tp.pass_start_utc, 'YYYY-MM-DD HH24:MI:SS') AS pass_start_utc,
    TO_CHAR(tp.pass_end_utc, 'YYYY-MM-DD HH24:MI:SS')   AS pass_end_utc,

    ROUND(
        (
            CAST(tp.pass_start_utc AS DATE) -
            CAST(
                LAG(tp.pass_end_utc) OVER (
                    PARTITION BY gs.station_id
                    ORDER BY tp.pass_start_utc
                ) AS DATE
            )
        ) * 1440,
        2
    ) AS turnaround_gap_mins,

    CASE
        WHEN LAG(tp.pass_end_utc) OVER (
                PARTITION BY gs.station_id
                ORDER BY tp.pass_start_utc
            ) IS NULL THEN 'FIRST_PASS_IN_WINDOW'
        WHEN (
                CAST(tp.pass_start_utc AS DATE) -
                CAST(
                    LAG(tp.pass_end_utc) OVER (
                        PARTITION BY gs.station_id
                        ORDER BY tp.pass_start_utc
                    ) AS DATE
                )
            ) * 1440 < 5 THEN 'TIGHT_TURNAROUND_WARNING'
        ELSE 'NORMAL_SLEW_BUFFER'
    END AS turnaround_status
    
FROM tracking_passes tp
JOIN ground_stations gs
ON gs.station_id = tp.station_id
JOIN satellites s
ON s.satellite_id = tp.satellite_id
ORDER BY gs.station_code, station_pass_seq;