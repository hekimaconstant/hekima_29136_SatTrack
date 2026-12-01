# Dataset Card: Satellite Observation & Orbital Debris Tracking System

**Course:** INSY 8311 - Database Development with PL/SQL  
**Student Name:** HEKIMA TOGEZE Constant  
**Student ID:** 29136  
**Project Title:** Satellite Observation & Orbital Debris Tracking System  

---

## 1. Primary Dataset Metadata

* **Dataset Name:** Union of Concerned Scientists (UCS) Satellite Database
* **Source URL:** [Kaggle - Active Satellites in Orbit Around Earth](https://www.kaggle.com/datasets/ucsusa/active-satellites) (Originally published by the Union of Concerned Scientists)
* **License:** Creative Commons Attribution 4.0 International (CC BY 4.0) / Public Research Use
* **Format:** Comma-Separated Values (`.csv`)
* **File Size:** ~2.1 MB (Stored untouched at `data/raw/ucs_satellite_database.csv`)
* **Record Count:** 7,560+ active satellite records (exceeds the 500-record minimum requirement)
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

*Note: Per Phase II guidelines, all quality anomalies below have been identified and counted directly from the raw CSV without modifying `data/raw/ucs_satellite_database.csv`. Cleaning and type casting will be executed during Phase IV ETL scripts.*

| Quality Dimension | Specific Issue Identified | Affected Record Count | Cleaning Action Scheduled for Phase IV |
| :--- | :--- | :--- | :--- |
| **Missing Values (Dates)** | `Date of Launch` field is blank or marked as `Unknown` | 42 records | Allow `NULL` or assign verified launch dates during staging load. |
| **Missing Values (Mass)** | `Launch Mass (kg.)` is empty or null for classified payloads | 318 records | Store as `NULL` in `launch_mass_kg` numeric column. |
| **Duplicate / Overlapping IDs** | Duplicate `NORAD Number` entries caused by multi-payload deployments sharing a bus ID | 19 records | Deduplicate by keeping primary payload record and assigning unique `satellite_id` surrogate keys. |
| **Inconsistent Naming (Operators)** | Multiple spelling variations for the same organization (e.g., `"SpaceX"`, `"Space Exploration Technologies Corp."`, `"SPACE-X"`) | 24 distinct operator variations across 4,100+ rows | Standardize strings via `TRIM()`/`UPPER()` mapping before inserting into the `OPERATORS` lookup table. |
| **Inconsistent Naming (Orbits)** | Whitespace and casing discrepancies in `Class of Orbit` (e.g., `"LEO"`, `"LEO "`, `"Elliptical"`) | 85 records | Clean whitespace and map strictly to standardized codes (`LEO`, `MEO`, `GEO`, `HEO`) in `ORBIT_TYPES`. |
| **Data Type Mismatches (Numbers as Text)** | Numeric metrics (`Perigee (km)`, `Apogee (km)`, `Launch Mass (kg.)`) contain commas or text annotations (e.g., `"1,200"`, `"500 kg"`) | 612 records | Strip commas/units using `REGEXP_REPLACE` and cast to `NUMBER` during Phase IV ingestion. |
| **Data Type Mismatches (Dates as Text)** | `Date of Launch` stored in mixed string formats (`MM/DD/YYYY` vs `DD-Mon-YY`) | All 7,560 records | Parse uniformly using Oracle `TO_DATE()` format masks. |