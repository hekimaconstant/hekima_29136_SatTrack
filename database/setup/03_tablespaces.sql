-- Name: HEKIMA TOGEZE Constant
-- Student ID: 29136
-- Group: Tuesday B
-- Project: Satellite Observation & Orbital Debris Tracking System

ALTER SESSION SET CONTAINER = tue_29136_hekima_SatelliteTracking_db;

-- 1. Data Tablespace
CREATE TABLESPACE sat_data
    DATAFILE 'C:\app\htc_pc\product\21c\oradata\XE\tue_29136_hekima_SatelliteTracking_db\sat_data01.dbf'
    SIZE 100M
    AUTOEXTEND ON NEXT 10M MAXSIZE 1G;


-- 2. Index Tablespace
CREATE TABLESPACE sat_index
    DATAFILE 'C:\app\htc_pc\product\21c\oradata\XE\tue_29136_hekima_SatelliteTracking_db\sat_index01.dbf'
    SIZE 50M
    AUTOEXTEND ON NEXT 10M MAXSIZE 500M;

-- 3. Temporary Tablespace
CREATE TEMPORARY TABLESPACE sat_temp
    TEMPFILE 'C:\app\htc_pc\product\21c\oradata\XE\tue_29136_hekima_SatelliteTracking_db\sat_temp01.dbf'
    SIZE 50M
    AUTOEXTEND ON NEXT 10M MAXSIZE 500M;

-- Assign defaults and unlimited quotas to constant_admin
ALTER USER hekima_admin
    DEFAULT TABLESPACE sat_data
    TEMPORARY TABLESPACE sat_temp
    QUOTA UNLIMITED ON sat_data
    QUOTA UNLIMITED ON sat_index;