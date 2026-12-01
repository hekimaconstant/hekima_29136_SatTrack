-- Name: HEKIMA TOGEZE Constant
-- Student ID: 29136
-- Group: Tuesday B
-- Course: INSY 8311 - Database Development with PL/SQL
-- Project: Satellite Observation & Orbital Debris Tracking System
-- Script: 03_prc_schedule_telemetry_pass.sql
-- Purpose: Validates satellite readiness and antenna availability, then books
--          a conflict-free pass window in TRACKING_PASSES using SAVEPOINT
--          transaction protection.
-- ============================================================================

ALTER SESSION SET CONTAINER = tue_29136_hekima_SatelliteTracking_db;

CREATE OR REPLACE PROCEDURE prc_schedule_telemetry_pass (
    p_satellite_id      IN  tracking_passes.satellite_id%TYPE,
    p_station_id        IN  tracking_passes.station_id%TYPE,
    p_pass_start_utc    IN  tracking_passes.pass_start_utc%TYPE,
    p_pass_end_utc      IN  tracking_passes.pass_end_utc%TYPE,
    p_max_elevation_deg IN  tracking_passes.max_elevation_deg%TYPE,
    p_signal_quality_db IN  tracking_passes.signal_quality_db%TYPE DEFAULT NULL,
    po_pass_id          OUT tracking_passes.pass_id%TYPE,
    po_schedule_status  OUT VARCHAR2
)
IS
    c_max_pass_minutes  CONSTANT PLS_INTEGER := 240;

    v_sat_validity      VARCHAR2(20);
    v_station_avail     VARCHAR2(20);
    v_duration_mins     NUMBER;

    e_invalid_window    EXCEPTION;
    e_inactive_sat      EXCEPTION;
    e_station_offline   EXCEPTION;
    e_station_conflict  EXCEPTION;
BEGIN
    SAVEPOINT sp_schedule_pass;

    -- Validate horizon elevation and pass duration bounds
    IF p_pass_start_utc IS NULL OR p_pass_end_utc IS NULL
        OR p_pass_end_utc <= p_pass_start_utc
        OR p_max_elevation_deg IS NULL
        OR p_max_elevation_deg < 0 OR p_max_elevation_deg > 90
        OR (p_signal_quality_db IS NOT NULL AND p_signal_quality_db < 0) THEN
        RAISE e_invalid_window;
    END IF;

    v_duration_mins := (CAST(p_pass_end_utc AS DATE) - CAST(p_pass_start_utc AS DATE)) * 1440;
    IF v_duration_mins > c_max_pass_minutes THEN
        RAISE e_invalid_window;
    END IF;

    -- Validate satellite tracking eligibility
    v_sat_validity := fn_validate_satellite_status(p_satellite_id);
    IF v_sat_validity <> 'VALID' THEN
        RAISE e_inactive_sat;
    END IF;

    -- Check ground station readiness and antenna time-slot conflicts
    v_station_avail := fn_check_station_availability(
        p_station_id   => p_station_id,
        p_window_start => p_pass_start_utc,
        p_window_end   => p_pass_end_utc
    );

    IF v_station_avail = 'OFFLINE' THEN
        RAISE e_station_offline;
    ELSIF v_station_avail = 'CONFLICT' THEN
        RAISE e_station_conflict;
    END IF;

    -- Insert confirmed tracking pass
    INSERT INTO tracking_passes (
        satellite_id,
        station_id,
        pass_start_utc,
        pass_end_utc,
        max_elevation_deg,
        signal_quality_db
    ) VALUES (
        p_satellite_id,
        p_station_id,
        p_pass_start_utc,
        p_pass_end_utc,
        p_max_elevation_deg,
        p_signal_quality_db
    )
    RETURNING pass_id INTO po_pass_id;

    po_schedule_status := 'SCHEDULED';

EXCEPTION
    WHEN e_invalid_window THEN
        ROLLBACK TO sp_schedule_pass;
        RAISE_APPLICATION_ERROR(
            -20006,
            'Invalid pass window or elevation: duration must be 1-' || c_max_pass_minutes ||
            ' mins and elevation within 0-90 degrees.'
        );
    WHEN e_inactive_sat THEN
        ROLLBACK TO sp_schedule_pass;
        RAISE_APPLICATION_ERROR(
            -20003,
            'Satellite ID ' || p_satellite_id || ' is RETIRED or DECAYING and cannot be scheduled.'
        );
    WHEN e_station_offline THEN
        ROLLBACK TO sp_schedule_pass;
        RAISE_APPLICATION_ERROR(
            -20004,
            'Ground Station ID ' || p_station_id || ' is currently OFFLINE or in MAINTENANCE.'
        );
    WHEN e_station_conflict THEN
        ROLLBACK TO sp_schedule_pass;
        RAISE_APPLICATION_ERROR(
            -20005,
            'Antenna time-slot conflict detected at Station ID ' || p_station_id ||
            '. Use prc_resolve_pass_conflict to override or re-route.'
        );
    WHEN OTHERS THEN
        ROLLBACK TO sp_schedule_pass;
        RAISE_APPLICATION_ERROR(
            -20099,
            'Unexpected error in prc_schedule_telemetry_pass: ' || SQLERRM
        );
END prc_schedule_telemetry_pass;
/

SHOW ERRORS PROCEDURE prc_schedule_telemetry_pass;