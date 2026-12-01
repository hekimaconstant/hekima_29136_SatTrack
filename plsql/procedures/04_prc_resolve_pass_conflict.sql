-- ============================================================================
-- Name: HEKIMA TOGEZE Constant
-- Student ID: 29136
-- Group: Tuesday B
-- Course: INSY 8311 - Database Development with PL/SQL
-- Project: Satellite Observation & Orbital Debris Tracking System
-- Script: 04_prc_resolve_pass_conflict.sql
-- Purpose: Implements Ground Station Administrator conflict resolution
--          ('OVERRIDE' cancels conflicting passes on the primary station;
--          'REROUTE' books the pass onto an alternate available station).
--          Executes atomically with SAVEPOINT/ROLLBACK.
-- ============================================================================

ALTER SESSION SET CONTAINER = tue_29136_hekima_SatelliteTracking_db;

CREATE OR REPLACE PROCEDURE prc_resolve_pass_conflict (
    p_satellite_id         IN     tracking_passes.satellite_id%TYPE,
    p_primary_station_id   IN     tracking_passes.station_id%TYPE,
    p_alternate_station_id IN     tracking_passes.station_id%TYPE DEFAULT NULL,
    p_pass_start_utc       IN     tracking_passes.pass_start_utc%TYPE,
    p_pass_end_utc         IN     tracking_passes.pass_end_utc%TYPE,
    p_max_elevation_deg    IN     tracking_passes.max_elevation_deg%TYPE,
    pio_resolution_mode    IN OUT VARCHAR2,
    po_cancelled_count     OUT    PLS_INTEGER,
    po_new_pass_id         OUT    tracking_passes.pass_id%TYPE
)
IS
    v_mode             VARCHAR2(20);
    v_target_station   tracking_passes.station_id%TYPE;
    v_dummy_status     VARCHAR2(30);

    e_invalid_mode     EXCEPTION;
    e_missing_alt      EXCEPTION;
BEGIN
    SAVEPOINT sp_resolve_conflict;

    v_mode := UPPER(TRIM(pio_resolution_mode));
    po_cancelled_count := 0;

    IF v_mode NOT IN ('OVERRIDE', 'REROUTE') THEN
        RAISE e_invalid_mode;
    END IF;

    IF v_mode = 'OVERRIDE' THEN
        -- Remove overlapping lower-priority passes on the primary station
        DELETE FROM tracking_passes tp
        WHERE tp.station_id = p_primary_station_id
            AND tp.pass_start_utc < p_pass_end_utc
            AND tp.pass_end_utc   > p_pass_start_utc;

        po_cancelled_count := SQL%ROWCOUNT;
        v_target_station   := p_primary_station_id;

    ELSIF v_mode = 'REROUTE' THEN
        IF p_alternate_station_id IS NULL
            OR p_alternate_station_id = p_primary_station_id THEN
            RAISE e_missing_alt;
        END IF;
        v_target_station := p_alternate_station_id;
    END IF;

    -- Schedule the priority pass on the resolved target station
    prc_schedule_telemetry_pass(
        p_satellite_id      => p_satellite_id,
        p_station_id        => v_target_station,
        p_pass_start_utc    => p_pass_start_utc,
        p_pass_end_utc      => p_pass_end_utc,
        p_max_elevation_deg => p_max_elevation_deg,
        p_signal_quality_db => NULL,
        po_pass_id          => po_new_pass_id,
        po_schedule_status  => v_dummy_status
    );

    pio_resolution_mode := v_mode || '_CONFIRMED';

EXCEPTION
    WHEN e_invalid_mode THEN
        ROLLBACK TO sp_resolve_conflict;
        RAISE_APPLICATION_ERROR(
            -20007,
            'Invalid resolution mode "' || NVL(pio_resolution_mode, 'NULL') ||
            '". Expected OVERRIDE or REROUTE.'
        );
    WHEN e_missing_alt THEN
        ROLLBACK TO sp_resolve_conflict;
        RAISE_APPLICATION_ERROR(
            -20007,
            'REROUTE mode requires a valid alternate_station_id different from primary_station_id.'
        );
    WHEN OTHERS THEN
        ROLLBACK TO sp_resolve_conflict;
        RAISE;
END prc_resolve_pass_conflict;
/

SHOW ERRORS PROCEDURE prc_resolve_pass_conflict;