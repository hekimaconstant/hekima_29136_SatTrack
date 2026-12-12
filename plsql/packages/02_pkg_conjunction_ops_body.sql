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

CREATE OR REPLACE PACKAGE BODY pkg_conjunction_ops AS

    c_crit_miss_km CONSTANT NUMBER := 0.5000;
    c_high_miss_km CONSTANT NUMBER := 2.0000;
    c_med_miss_km  CONSTANT NUMBER := 10.0000;

    FUNCTION fn_risk_tier (
        p_risk_score IN conjunction_events.collision_probability%TYPE
    ) RETURN conjunction_events.risk_level%TYPE IS
    BEGIN
        IF p_risk_score >= 0.75 THEN
            RETURN 'CRITICAL';
        ELSIF p_risk_score >= 0.40 THEN
            RETURN 'HIGH';
        ELSIF p_risk_score >= 0.15 THEN
            RETURN 'MEDIUM';
        ELSE
            RETURN 'LOW';
        END IF;
    END fn_risk_tier;

    FUNCTION fn_calculate_risk_score (
        p_miss_distance_km IN conjunction_events.miss_distance_km%TYPE,
        p_altitude_km      IN satellites.altitude_km%TYPE DEFAULT 550
    ) RETURN conjunction_events.collision_probability%TYPE IS
        v_base_score NUMBER;
        v_alt_factor NUMBER;
        v_score      conjunction_events.collision_probability%TYPE;
    BEGIN
        IF p_miss_distance_km IS NULL OR p_miss_distance_km < 0 THEN
            RETURN 0;
        END IF;

        IF p_miss_distance_km <= c_crit_miss_km THEN
            v_base_score := 0.90;
        ELSIF p_miss_distance_km <= c_high_miss_km THEN
            v_base_score := 0.65;
        ELSIF p_miss_distance_km <= c_med_miss_km THEN
            v_base_score := 0.30;
        ELSE
            v_base_score := 0.05;
        END IF;

        IF NVL(p_altitude_km, 550) BETWEEN 400 AND 1200 THEN
            v_alt_factor := 1.05;
        ELSE
            v_alt_factor := 0.95;
        END IF;

        v_score := LEAST(1, ROUND(v_base_score * v_alt_factor, 4));
        RETURN v_score;
    END fn_calculate_risk_score;

    FUNCTION fn_check_station_availability (
        p_station_id   IN ground_stations.station_id%TYPE,
        p_window_start IN tracking_passes.pass_start_utc%TYPE,
        p_window_end   IN tracking_passes.pass_end_utc%TYPE
    ) RETURN VARCHAR2 IS
        v_conflict_count PLS_INTEGER := 0;
        v_station_status ground_stations.station_status%TYPE;
    BEGIN
        IF p_window_end <= p_window_start THEN
            RETURN 'INVALID_WINDOW';
        END IF;

        SELECT station_status
        INTO v_station_status
        FROM ground_stations
        WHERE station_id = p_station_id;

        IF UPPER(v_station_status) IN ('OFFLINE', 'MAINTENANCE', 'INACTIVE') THEN
            RETURN 'UNAVAILABLE';
        END IF;

        SELECT COUNT(*)
        INTO v_conflict_count
        FROM tracking_passes
        WHERE station_id = p_station_id
            AND pass_start_utc < p_window_end
            AND pass_end_utc   > p_window_start;

        IF v_conflict_count > 0 THEN
            RETURN 'CONFLICT';
        END IF;

        RETURN 'AVAILABLE';
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'UNKNOWN_STATION';
    END fn_check_station_availability;

    FUNCTION fn_validate_satellite_status (
        p_satellite_id IN satellites.satellite_id%TYPE
    ) RETURN VARCHAR2 IS
        v_status satellites.operational_status%TYPE;
    BEGIN
        SELECT operational_status
        INTO v_status
        FROM satellites
        WHERE satellite_id = p_satellite_id;

        RETURN NVL(v_status, 'UNKNOWN');
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'NOT_FOUND';
    END fn_validate_satellite_status;

    FUNCTION fn_get_event_severity (
        p_conjunction_id IN conjunction_events.conjunction_id%TYPE
    ) RETURN conjunction_events.risk_level%TYPE IS
        v_risk_level conjunction_events.risk_level%TYPE;
    BEGIN
        SELECT risk_level
        INTO v_risk_level
        FROM conjunction_events
        WHERE conjunction_id = p_conjunction_id;

        RETURN v_risk_level;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'UNKNOWN';
    END fn_get_event_severity;

    FUNCTION fn_get_station_pass_count (
        p_station_id IN ground_stations.station_id%TYPE,
        p_from_utc   IN tracking_passes.pass_start_utc%TYPE DEFAULT NULL,
        p_to_utc     IN tracking_passes.pass_end_utc%TYPE   DEFAULT NULL
    ) RETURN NUMBER IS
        v_count NUMBER := 0;
    BEGIN
        SELECT COUNT(*)
        INTO v_count
        FROM tracking_passes
        WHERE station_id = p_station_id
            AND (p_from_utc IS NULL OR pass_start_utc >= p_from_utc)
            AND (p_to_utc   IS NULL OR pass_end_utc   <= p_to_utc);

        RETURN v_count;
    END fn_get_station_pass_count;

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
    ) IS
        v_orbit_id orbit_types.orbit_type_id%TYPE;
    BEGIN
        SELECT orbit_type_id
        INTO v_orbit_id
        FROM orbit_types
        WHERE orbit_code = p_orbit_code;

        IF pio_status IS NULL THEN
            pio_status := 'ACTIVE';
        END IF;

        INSERT INTO satellites (
            norad_cat_id,
            object_name,
            object_type,
            operator_id,
            orbit_type_id,
            launch_date,
            inclination_deg,
            altitude_km,
            operational_status
        ) VALUES (
            p_norad_cat_id,
            p_object_name,
            p_object_type,
            p_operator_id,
            v_orbit_id,
            p_launch_date,
            p_inclination_deg,
            p_altitude_km,
            pio_status
        )
        RETURNING satellite_id INTO po_satellite_id;
    END prc_register_satellite;

    PROCEDURE prc_ingest_conjunction_event (
        p_primary_sat_id       IN  conjunction_events.primary_sat_id%TYPE,
        p_secondary_sat_id     IN  conjunction_events.secondary_sat_id%TYPE,
        p_closest_approach_utc IN  conjunction_events.closest_approach_utc%TYPE,
        p_miss_distance_km     IN  conjunction_events.miss_distance_km%TYPE,
        po_conjunction_id      OUT conjunction_events.conjunction_id%TYPE,
        po_risk_level          OUT conjunction_events.risk_level%TYPE
    ) IS
        v_alt_km satellites.altitude_km%TYPE;
        v_score  conjunction_events.collision_probability%TYPE;
    BEGIN
        BEGIN
            SELECT altitude_km
            INTO v_alt_km
            FROM satellites
            WHERE satellite_id = p_primary_sat_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                v_alt_km := 550;
        END;

        v_score := pkg_conjunction_ops.fn_calculate_risk_score(
            p_miss_distance_km => p_miss_distance_km,
            p_altitude_km      => v_alt_km
        );
        po_risk_level := fn_risk_tier(v_score);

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
            v_score,
            po_risk_level
        )
        RETURNING conjunction_id INTO po_conjunction_id;
    END prc_ingest_conjunction_event;

    PROCEDURE prc_schedule_telemetry_pass (
        p_satellite_id      IN  tracking_passes.satellite_id%TYPE,
        p_station_id        IN  tracking_passes.station_id%TYPE,
        p_pass_start_utc    IN  tracking_passes.pass_start_utc%TYPE,
        p_pass_end_utc      IN  tracking_passes.pass_end_utc%TYPE,
        p_max_elevation_deg IN  tracking_passes.max_elevation_deg%TYPE,
        p_signal_quality_db IN  tracking_passes.signal_quality_db%TYPE DEFAULT NULL,
        po_pass_id          OUT tracking_passes.pass_id%TYPE,
        po_schedule_status  OUT VARCHAR2
    ) IS
        v_avail VARCHAR2(30);
    BEGIN
        v_avail := pkg_conjunction_ops.fn_check_station_availability(
            p_station_id   => p_station_id,
            p_window_start => p_pass_start_utc,
            p_window_end   => p_pass_end_utc
        );

        IF v_avail <> 'AVAILABLE' THEN
            po_pass_id := NULL;
            po_schedule_status := v_avail;
            RETURN;
        END IF;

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
    END prc_schedule_telemetry_pass;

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
    ) IS
        v_status VARCHAR2(30);
    BEGIN
        po_cancelled_count := 0;
        po_new_pass_id     := NULL;

        IF pio_resolution_mode IS NULL THEN
            pio_resolution_mode := 'ALTERNATE_STATION';
        END IF;

        IF UPPER(pio_resolution_mode) = 'PREEMPT' THEN
            DELETE FROM tracking_passes
            WHERE station_id = p_primary_station_id
                AND pass_start_utc < p_pass_end_utc
                AND pass_end_utc   > p_pass_start_utc;

            po_cancelled_count := SQL%ROWCOUNT;

            prc_schedule_telemetry_pass(
                p_satellite_id      => p_satellite_id,
                p_station_id        => p_primary_station_id,
                p_pass_start_utc    => p_pass_start_utc,
                p_pass_end_utc      => p_pass_end_utc,
                p_max_elevation_deg => p_max_elevation_deg,
                p_signal_quality_db => NULL,
                po_pass_id          => po_new_pass_id,
                po_schedule_status  => v_status
            );
            pio_resolution_mode := v_status;
        ELSIF p_alternate_station_id IS NOT NULL THEN
            prc_schedule_telemetry_pass(
                p_satellite_id      => p_satellite_id,
                p_station_id        => p_alternate_station_id,
                p_pass_start_utc    => p_pass_start_utc,
                p_pass_end_utc      => p_pass_end_utc,
                p_max_elevation_deg => p_max_elevation_deg,
                p_signal_quality_db => NULL,
                po_pass_id          => po_new_pass_id,
                po_schedule_status  => v_status
            );
            pio_resolution_mode := v_status;
        ELSE
            pio_resolution_mode := 'UNRESOLVED';
        END IF;
    END prc_resolve_pass_conflict;

    PROCEDURE prc_bulk_reclassify_events (
        p_min_miss_km      IN  conjunction_events.miss_distance_km%TYPE DEFAULT 0,
        po_processed_count OUT PLS_INTEGER
    ) IS
        TYPE t_event_tab IS TABLE OF conjunction_events%ROWTYPE INDEX BY PLS_INTEGER;
        v_rows t_event_tab;
        v_idx  PLS_INTEGER;
    BEGIN
        po_processed_count := 0;

        SELECT *
        BULK COLLECT INTO v_rows
        FROM conjunction_events
        WHERE miss_distance_km >= p_min_miss_km;

        IF v_rows.COUNT = 0 THEN
            RETURN;
        END IF;

        v_idx := v_rows.FIRST;
        WHILE v_idx IS NOT NULL LOOP
            v_rows(v_idx).collision_probability := pkg_conjunction_ops.fn_calculate_risk_score(
                p_miss_distance_km => v_rows(v_idx).miss_distance_km,
                p_altitude_km      => 550
            );
            v_rows(v_idx).risk_level := fn_risk_tier(v_rows(v_idx).collision_probability);
            v_idx := v_rows.NEXT(v_idx);
        END LOOP;

        FORALL i IN INDICES OF v_rows
            UPDATE conjunction_events
            SET collision_probability = v_rows(i).collision_probability,
                risk_level            = v_rows(i).risk_level
            WHERE conjunction_id = v_rows(i).conjunction_id;

        po_processed_count := v_rows.COUNT;
    END prc_bulk_reclassify_events;

END pkg_conjunction_ops;
/

SHOW ERRORS PACKAGE BODY pkg_conjunction_ops;