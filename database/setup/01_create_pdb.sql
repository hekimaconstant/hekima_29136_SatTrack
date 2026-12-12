-- Name: HEKIMA TOGEZE Constant
-- Student ID: 29136
-- Group: Tuesday B
-- Project: Satellite Observation & Orbital Debris Tracking System

ALTER SESSION SET CONTAINER = CDB$ROOT;

CREATE PLUGGABLE DATABASE tue_29136_hekima_SatelliteTracking_db
    ADMIN USER pdb_init_admin IDENTIFIED BY "<replace-with-local-password>"
    FILE_NAME_CONVERT = (
    'C:\app\htc_pc\product\21c\oradata\XE\pdbseed\',
    'C:\app\htc_pc\product\21c\oradata\XE\tue_29136_hekima_SatelliteTracking_db\'
);

ALTER PLUGGABLE DATABASE tue_29136_hekima_SatelliteTracking_db OPEN;

ALTER PLUGGABLE DATABASE tue_29136_hekima_SatelliteTracking_db SAVE STATE;