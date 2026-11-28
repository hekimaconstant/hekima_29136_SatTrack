-- Name: HEKIMA TOGEZE Constant
-- Student ID: 29136
-- Group: Tuesday B
-- Project: Satellite Observation & Orbital Debris Tracking System


-- Check PDB exist
ALTER SESSION SET CONTAINER = CDB$ROOT;
SELECT name, open_mode FROM v$pdbs WHERE name = UPPER('tue_29136_hekima_SatelliteTracking_db');

-- Archive Log Mode
SELECT name, log_mode FROM v$database;

ALTER SESSION SET CONTAINER = tue_29136_hekima_SatelliteTracking_db;

-- Check tablespaces
SELECT username, default_tablespace, temporary_tablespace
FROM dba_users
WHERE username = 'HEKIMA_ADMIN';


SELECT
    tablespace_name,
    file_name,
    ROUND(bytes / 1024 / 1024, 2) AS size_mb,
    autoextensible,
    ROUND(maxbytes / 1024 / 1024, 2) AS max_size_mb
FROM dba_data_files
WHERE tablespace_name IN (UPPER('sat_data'), UPPER('sat_index'))
UNION ALL
SELECT
    tablespace_name,
    file_name,
    ROUND(bytes / 1024 / 1024, 2) AS size_mb,
    autoextensible,
    ROUND(maxbytes / 1024 / 1024, 2) AS max_size_mb
FROM dba_temp_files
WHERE tablespace_name = UPPER('sat_temp');