-- Name: HEKIMA TOGEZE Constant
-- Student ID: 29136
-- Group: Tuesday B
-- Course: INSY 8311 - Database Development with PL/SQL
-- Project: Satellite Observation & Orbital Debris Tracking System
-- Script: tests/01_compile_verification.sql
-- Screenshot Evidence: screenshots/tests/01_compile_objects_and_pkg.png
-- Purpose: Proves that all standalone functions, procedures, and package
--          objects compiled cleanly with STATUS = 'VALID' and zero errors
--          in tue_29136_hekima_SatelliteTracking_db.
-- ============================================================================

ALTER SESSION SET CONTAINER = tue_29136_hekima_SatelliteTracking_db;
SET SERVEROUTPUT ON SIZE UNLIMITED;
SET LINESIZE 140;
SET PAGESIZE 100;

SHOW CON_NAME;

-- Verify compilation status objects
COLUMN object_name FORMAT A32;
COLUMN object_type FORMAT A16;
COLUMN status      FORMAT A10;
COLUMN compiled_at FORMAT A20;

SELECT object_name,
        object_type,
        status,
        TO_CHAR(last_ddl_time, 'YYYY-MM-DD HH24:MI:SS') AS compiled_at
  FROM user_objects
  WHERE object_type IN ('FUNCTION', 'PROCEDURE', 'PACKAGE', 'PACKAGE BODY')
  ORDER BY object_type, object_name;

-- Confirm zero compilation errors exist
SELECT name,
      type,
      line,
      position,
      text
  FROM user_errors
  ORDER BY name, sequence;