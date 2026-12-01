-- ============================================================================
-- Name: HEKIMA TOGEZE Constant
-- Student ID: 29136
-- Group: Tuesday B
-- Course: INSY 8311 - Database Development with PL/SQL
-- Project: Satellite Observation & Orbital Debris Tracking System
-- Script: 01_pkg_conjunction_ops_spec.sql
-- Purpose: Public interface specification for pkg_conjunction_ops grouping
--          risk calculation, station validation, conjunction ingestion,
--          telemetry pass scheduling, conflict resolution, and bulk updates.
-- ============================================================================

ALTER SESSION SET CONTAINER = tue_29136_hekima_SatelliteTracking_db;

CREATE OR REPLACE PACKAGE pkg_conjunction_ops AS

    -- Shared operational threshold constants (no magic numbers in body)
    c_crit_miss_km      CONSTANT conjunction_events.miss_distance_km%TYPE := 0.5000;
    c_high_miss_km      CONSTANT conjunction_events.miss_distance_km%TYPE := 2.0000;
    c_med_miss_km       CONSTANT conjunction_events.miss_distance_km%TYPE := 10.0000;
    c_max_pass_minutes  CONSTANT PLS_INTEGER := 240;
    c_bulk_batch_size   CONSTANT PLS_INTEGER := 100;

    -- Public Functions
    FUNCTION fn_calculate_risk_score (
        p_miss_distance_km IN conjunction_events.miss_distance_km%TYPE,
        p_altitude_km      IN satellites.altitude_km%TYPE DEFAULT 550
    ) RETURN conjunction_events.collision_probability%TYPE;

    FUNCTION fn_check_station_availability (
        p_station_id   IN ground_stations.station_id%TYPE,
        p_window_start IN tracking_passes.pass_start_utc%TYPE,
        p_window_end   IN tracking_passes.pass_end_utc%TYPE
    ) RETURN VARCHAR2;

    FUNCTION fn_validate_satellite_status (
        p_satellite_id IN satellites.satellite_id%TYPE
    ) RETURN VARCHAR2;

    FUNCTION fn_get_event_severity (
        p_conjunction_id IN conjunction_events.conjunction_id%TYPE
    ) RETURN conjunction_events.risk_level%TYPE;

    FUNCTION fn_get_station_pass_count (
        p_station_id IN ground_stations.station_id%TYPE,
        p_from_utc   IN tracking_passes.pass_start_utc%TYPE DEFAULT NULL,
        p_to_utc     IN tracking_passes.pass_end_utc%TYPE   DEFAULT NULL
    ) RETURN NUMBER;

    -- Public Procedures
    PROCEDURE prc_register_satellite (
        p_norad_cat_id    IN     satellites.norad_cat_id%TYPE,
        p_object_name     IN     satellites.object_name%TYPE,
        p_object_type     IN     satellites.object_type%TYPE,
        p_operator_id     IN     satellites.operator_id%TYPE,
        p_orbit_code      IN     orbit_types.orbit_code%TYPE,
        p_launch_date     IN     satellites.launch_date%TYPE,
        p_inclination_deg IN     satellites.inclination_deg%TYPE,
        p_altitude_km     IN     satellites.altitude_km%TYPE,
        pio_status        IN OUT satellites.operational_status%TYPE,
        po_satellite_id   OUT    satellites.satellite_id%TYPE
    );

    PROCEDURE prc_ingest_conjunction_event (
        p_primary_sat_id       IN  conjunction_events.primary_sat_id%TYPE,
        p_secondary_sat_id     IN  conjunction_events.secondary_sat_id%TYPE,
        p_closest_approach_utc IN  conjunction_events.closest_approach_utc%TYPE,
        p_miss_distance_km     IN  conjunction_events.miss_distance_km%TYPE,
        po_conjunction_id      OUT conjunction_events.conjunction_id%TYPE,
        po_risk_level          OUT conjunction_events.risk_level%TYPE
    );

    PROCEDURE prc_schedule_telemetry_pass (
        p_satellite_id      IN  tracking_passes.satellite_id%TYPE,
        p_station_id        IN  tracking_passes.station_id%TYPE,
        p_pass_start_utc    IN  tracking_passes.pass_start_utc%TYPE,
        p_pass_end_utc      IN  tracking_passes.pass_end_utc%TYPE,
        p_max_elevation_deg IN  tracking_passes.max_elevation_deg%TYPE,
        p_signal_quality_db IN  tracking_passes.signal_quality_db%TYPE DEFAULT NULL,
        po_pass_id          OUT tracking_passes.pass_id%TYPE,
        po_schedule_status  OUT VARCHAR2
    );

    PROCEDURE prc_resolve_pass_conflict (
        p_satellite_id         IN     tracking_passes.satellite_id%TYPE,
        p_primary_station_id   IN     tracking_passes.station_id%TYPE,
        p_alternate_station_id IN     tracking_passes.station_id%TYPE DEFAULT NULL,
        p_pass_start_utc       IN     tracking_passes.pass_start_utc%TYPE,
        p_pass_end_utc         IN     tracking_passes.pass_end_utc%TYPE,
        p_max_elevation_deg    IN     tracking_passes.max_elevation_deg%TYPE,
        pio_resolution_mode    IN OUT VARCHAR2,
        po_cancelled_count     OUT    PLS_INTEGER,
        po_new_pass_id         OUT    tracking_passes.pass_id%TYPE
    );

    PROCEDURE prc_bulk_reclassify_events (
        p_min_miss_km      IN  conjunction_events.miss_distance_km%TYPE DEFAULT 0,
        po_processed_count OUT PLS_INTEGER
    );

END pkg_conjunction_ops;
/

SHOW ERRORS PACKAGE pkg_conjunction_ops;