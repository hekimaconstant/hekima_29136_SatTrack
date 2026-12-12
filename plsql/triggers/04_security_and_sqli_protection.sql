-- Name: HEKIMA TOGEZE Constant
-- Student ID: 29136
-- Group: Tuesday B
-- Course: INSY 8311 - Database Development with PL/SQL
-- Project: Satellite Observation & Orbital Debris Tracking System
-- Target PDB: tue_29136_hekima_SatelliteTracking_db
-- Script: plsql/triggers/04_security_and_sqli_protection.sql
-- Purpose: Implements least-privilege roles (role_soc_analyst, role_db_auditor,
--          role_readonly_viewer), creates a restricted user for privilege-denial
--          testing, and demonstrates parameterized SQL vs. vulnerable dynamic
--          SQL to prevent SQL Injection.
-- ============================================================================

ALTER SESSION SET CONTAINER = tue_29136_hekima_SatelliteTracking_db;
SHOW CON_NAME;

-- Create least-privilege database roles
CREATE ROLE role_soc_analyst;
CREATE ROLE role_db_auditor;
CREATE ROLE role_readonly_viewer;


-- Grant read-only catalog access to viewer
GRANT SELECT ON operators          TO role_readonly_viewer;
GRANT SELECT ON orbit_types        TO role_readonly_viewer;
GRANT SELECT ON ground_stations    TO role_readonly_viewer;
GRANT SELECT ON satellites         TO role_readonly_viewer;


-- Grant DML + execute rights to SOC analysts
GRANT role_readonly_viewer TO role_soc_analyst;
GRANT SELECT, INSERT, UPDATE, DELETE ON tracking_passes    TO role_soc_analyst;
GRANT SELECT, INSERT, UPDATE, DELETE ON conjunction_events TO role_soc_analyst;
GRANT SELECT, INSERT, UPDATE         ON conjunction_alerts TO role_soc_analyst;
GRANT EXECUTE ON pkg_conjunction_ops TO role_soc_analyst;


-- Grant auditor read-only access to audit logs & holidays
GRANT SELECT ON dml_audit_log TO role_db_auditor;
GRANT SELECT ON holidays      TO role_db_auditor;


-- Create a restricted test user with ONLY read access to test privilege denial
CREATE USER sat_viewer_user IDENTIFIED BY "<replace-with-local-password>"
    DEFAULT TABLESPACE sat_data
    TEMPORARY TABLESPACE sat_temp
    QUOTA 0M ON sat_data;

GRANT CREATE SESSION TO sat_viewer_user;
GRANT role_readonly_viewer TO sat_viewer_user;
/



-- SQL Injection Safe Lookup Procedure
CREATE OR REPLACE PROCEDURE prc_safe_satellite_search (
    p_object_name_filter IN  VARCHAR2,
    po_match_count       OUT NUMBER
)
IS
    v_sql VARCHAR2(500);
BEGIN
    
    -- Strict input validation rejecting injection metacharacters
    IF REGEXP_LIKE(p_object_name_filter, '['';\-]|(--)|(/\*)|(\bOR\b)|(\bUNION\b)', 'i') THEN
        RAISE_APPLICATION_ERROR(
            -20110,
            'SECURITY BLOCK: Potential SQL injection payload detected in search filter.'
        );
    END IF;


    -- Parameterized dynamic SQL using bind variable (:1) instead of concatenation
    v_sql := 'SELECT COUNT(*) FROM satellites WHERE UPPER(object_name) LIKE :1';
    EXECUTE IMMEDIATE v_sql INTO po_match_count USING '%' || UPPER(TRIM(p_object_name_filter)) || '%';
END prc_safe_satellite_search;
/

SHOW ERRORS PROCEDURE prc_safe_satellite_search;