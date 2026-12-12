# Dataset Card: Satellite Observation & Orbital Debris Tracking System

**Course:** INSY 8311 - Database Development with PL/SQL  
**Student Name:** HEKIMA TOGEZE Constant  
**Student ID:** 29136  
**Project Title:** Satellite Observation & Orbital Debris Tracking System  

---

## 1. Primary Dataset Metadata

* **Dataset Name:** Union of Concerned Scientists (UCS) Satellite Database
* **Source URL:** Kaggle/Union of Concerned Scientists satellite data
* **License:** Public research use; verify the source licence before external publication
* **Format:** Comma-Separated Values (`.csv`)
* **Primary File:** `data/raw/database_satellites.csv`
* **Primary File Size:** 344,472 bytes
* **Primary Record Count:** 1,420 data records
* **Supplementary File:** `data/raw/ground_station.csv`
* **Supplementary File Size:** 83,746 bytes
* **Supplementary Record Count:** 665 data records
* **Combined Record Count:** 2,085 data records
* **Demonstration Staging:** Phase IV does not import these files automatically. The staging script creates 260 demonstration satellite rows and 260 demonstration pass/conjunction rows for a controlled in-class presentation.
* **Date Collected:** November 2026
* **Unit of Analysis (What One Record Represents):** Each row represents one active artificial satellite orbiting Earth, detailing its catalog identification, operating organization, country of registry, orbital geometry (perigee, apogee, inclination), physical launch mass, and mission purpose.
* **Privacy & Anonymization:** The dataset contains purely institutional, governmental, and aerospace technical telemetry. Zero personal identifiable information (PII) such as personal names, phone numbers, or national ID numbers exists in the raw file.

---

## 2. Supplementary Operational Data Sources

To support full end-to-end relational modeling for ground station scheduling and close-approach collision alerts, two supplementary public reference catalogs are documented alongside the primary satellite catalog:

1. **NASA Near Space Network / Ground Station Catalog:** Provides geographical coordinates (latitude, longitude, elevation) and communication frequency bands (S-Band, X-Band, Ka-Band) for ground tracking antennas (`GROUND_STATIONS`).
2. **CelesTrak Conjunction & Debris Catalog:** Provides public Two-Line Element (TLE) orbital proximity metrics and debris identifiers used to model close-approach events (`CONJUNCTION_EVENTS`).

---

## 3. Data Quality Audit Report (Raw File Assessment)

*Note: These counts were calculated directly from the two raw CSV files without modifying them.*

| Quality Dimension | Specific Issue Identified | Affected Record Count | Cleaning Action Scheduled for Phase IV |
| :--- | :--- | :--- | :--- |
| **Missing Values (Dates)** | `Date of Launch` is blank | 4 records | Parse valid values and allow `NULL` where launch date is unavailable. |
| **Missing Values (Mass)** | `Launch Mass (Kilograms)` is blank | 103 records | A real ETL load should store these values as `NULL`. |
| **Duplicate NORAD IDs** | One NORAD number is repeated | 1 duplicate value; 1,419 unique populated NORAD values | Deduplicate with `ROWID` or a uniqueness rule while retaining the lowest staging row. |
| **Orbit Classification** | Orbit values include `LEO`, `GEO`, `MEO`, `Elliptical`, and one blank | 780 LEO, 506 GEO, 96 MEO, 37 Elliptical, 1 blank | Map recognized orbit codes to `ORBIT_TYPES`; review the Elliptical/blank values during ingestion. |
| **Ground Station Coordinates** | Latitude or longitude is blank | 6 records for each coordinate | Preserve as `NULL` or reject invalid coordinates according to a documented real-data rule. |
| **Ground Station Names** | Each populated station name is unique | 665 unique names | Use a unique station-code rule or a different natural key for the real CSV. |