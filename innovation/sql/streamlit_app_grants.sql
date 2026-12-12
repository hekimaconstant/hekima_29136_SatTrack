-- SatTrack Streamlit application grants
-- Run as the schema owner (HEKIMA_ADMIN in the submitted project) or DBA.
-- Review the role name before execution. No passwords are stored here.

GRANT SELECT ON operators TO role_soc_analyst;
GRANT SELECT ON orbit_types TO role_soc_analyst;
GRANT SELECT ON ground_stations TO role_soc_analyst;
GRANT SELECT ON satellites TO role_soc_analyst;
GRANT SELECT ON tracking_passes TO role_soc_analyst;
GRANT SELECT ON conjunction_events TO role_soc_analyst;
GRANT SELECT ON conjunction_alerts TO role_soc_analyst;
GRANT SELECT ON holidays TO role_soc_analyst;
GRANT SELECT ON dml_audit_log TO role_soc_analyst;
GRANT SELECT ON vw_satellite_pass_report TO role_soc_analyst;
GRANT SELECT ON vw_conjunction_risk_summary TO role_soc_analyst;
GRANT SELECT ON vw_pending_critical_alerts TO role_soc_analyst;
GRANT SELECT ON stg_satellites_raw TO role_soc_analyst;
GRANT SELECT ON stg_passes_conjunctions_raw TO role_soc_analyst;
GRANT SELECT ON etl_cleaning_log TO role_soc_analyst;

GRANT EXECUTE ON prc_register_satellite TO role_soc_analyst;
GRANT EXECUTE ON prc_ingest_conjunction_event TO role_soc_analyst;
GRANT EXECUTE ON prc_schedule_telemetry_pass TO role_soc_analyst;
GRANT EXECUTE ON prc_resolve_pass_conflict TO role_soc_analyst;
GRANT EXECUTE ON prc_bulk_reclassify_events TO role_soc_analyst;
GRANT EXECUTE ON prc_safe_satellite_search TO role_soc_analyst;
GRANT EXECUTE ON fn_calculate_risk_score TO role_soc_analyst;
GRANT EXECUTE ON fn_check_station_availability TO role_soc_analyst;
GRANT EXECUTE ON fn_validate_satellite_status TO role_soc_analyst;
GRANT EXECUTE ON fn_get_event_severity TO role_soc_analyst;
GRANT EXECUTE ON fn_get_station_pass_count TO role_soc_analyst;
GRANT EXECUTE ON fn_check_dml_restriction TO role_soc_analyst;
