# Step-by-Step Normalization & Raw Field Mapping

**Course:** INSY 8311 - Database Development with PL/SQL  
**Student Name:** HEKIMA TOGEZE Constant  
**Student ID:** 29136  

---

## 1. Overview of Entities Identified

From the raw aerospace catalog and operational tracking requirements, **7 normalized relational tables** were identified:
1. `OPERATORS` (Lookup table for space agencies and commercial satellite owners)
2. `ORBIT_TYPES` (Lookup table for orbital altitude regimes: LEO, MEO, GEO, HEO)
3. `SATELLITES` (Master catalog of active spacecraft)
4. `GROUND_STATIONS` (Physical Earth-based antenna dishes)
5. `CONJUNCTION_EVENTS` (Close-approach collision risk events between satellites and debris)
6. `TELEMETRY_SCHEDULES` (Junction/operational table resolving the Many-to-Many relationship between `SATELLITES` and `GROUND_STATIONS`)
7. `CONJUNCTION_ALERTS_LOG` (Automated audit trail for high-risk conjunction triggers)

---

## 2. Step-by-Step Normalization ($UNF \rightarrow 1NF \rightarrow 2NF \rightarrow 3NF$)

### Step A: Unnormalized Form ($UNF$)
In the raw combined operational feed, a single satellite record contains repeating groups of scheduled ground station passes and close-approach warnings embedded inside multi-valued text lists.

| norad_id | sat_name | operator_name | operator_country | orbit_code | orbit_desc | perigee_km | tracking_passes (Repeating Group) |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| `44713` | `STARLINK-1007` | `SpaceX` | `USA` | `LEO` | `Low Earth Orbit` | `540` | `[GS-01 @ 08:00, GS-04 @ 11:30]` |
| `25544` | `ISS (ZARYA)` | `NASA / Roscosmos` | `International` | `LEO` | `Low Earth Orbit` | `418` | `[GS-01 @ 09:15, GS-02 @ 14:00, GS-05 @ 18:20]` |
| `40258` | `INTELSAT 30` | `Intelsat` | `Luxembourg` | `GEO` | `Geostationary Orbit` | `35786` | `[GS-03 @ 00:00]` |

---

### Step B: First Normal Form ($1NF$)
* **Dependency Removed:** Eliminated **repeating groups** (`tracking_passes`) so that every column holds a single atomic value and every row is uniquely identified by the composite primary key `(norad_id, station_code, window_start)`.

| norad_id (PK) | station_code (PK) | window_start (PK) | sat_name | operator_name | operator_country | orbit_code | orbit_desc | perigee_km |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| `44713` | `GS-01` | `2026-11-10 08:00` | `STARLINK-1007` | `SpaceX` | `USA` | `LEO` | `Low Earth Orbit` | `540` |
| `44713` | `GS-04` | `2026-11-10 11:30` | `STARLINK-1007` | `SpaceX` | `USA` | `LEO` | `Low Earth Orbit` | `540` |
| `25544` | `GS-01` | `2026-11-10 09:15` | `ISS (ZARYA)` | `NASA / Roscosmos` | `International` | `LEO` | `Low Earth Orbit` | `418` |
| `40258` | `GS-03` | `2026-11-10 00:00` | `INTELSAT 30` | `Intelsat` | `Luxembourg` | `GEO` | `Geostationary Orbit` | `35786` |

---

### Step C: Second Normal Form ($2NF$)
* **Dependency Removed:** Removed **partial dependencies** where satellite attributes (`sat_name`, `operator_name`, `operator_country`, `orbit_code`, `orbit_desc`, `perigee_km`) depended only on `norad_id` rather than the full composite key `(norad_id, station_code, window_start)`, splitting them into `SATELLITES` and `TELEMETRY_SCHEDULES`.

**Table: `SATELLITES` (2NF)**
| norad_id (PK) | sat_name | operator_name | operator_country | orbit_code | orbit_desc | perigee_km |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| `44713` | `STARLINK-1007` | `SpaceX` | `USA` | `LEO` | `Low Earth Orbit` | `540` |
| `25544` | `ISS (ZARYA)` | `NASA / Roscosmos` | `International` | `LEO` | `Low Earth Orbit` | `418` |
| `40258` | `INTELSAT 30` | `Intelsat` | `Luxembourg` | `GEO` | `Geostationary Orbit` | `35786` |

**Table: `TELEMETRY_SCHEDULES` (2NF)**
| schedule_id (PK) | norad_id (FK) | station_code (FK) | window_start | status |
| :--- | :--- | :--- | :--- | :--- |
| `101` | `44713` | `GS-01` | `2026-11-10 08:00` | `SCHEDULED` |
| `102` | `44713` | `GS-04` | `2026-11-10 11:30` | `SCHEDULED` |
| `103` | `25544` | `GS-01` | `2026-11-10 09:15` | `COMPLETED` |

---

### Step D: Third Normal Form ($3NF$)
* **Dependency Removed:** Removed **transitive dependencies** where `operator_country` depended on `operator_name` (non-key attribute) and `orbit_desc` depended on `orbit_code` (non-key attribute), extracting them into dedicated `OPERATORS` and `ORBIT_TYPES` lookup tables.

**Table: `OPERATORS` (3NF)**
| operator_id (PK) | operator_name | country | operator_type |
| :--- | :--- | :--- | :--- |
| `1` | `SpaceX` | `USA` | `Commercial` |
| `2` | `NASA / Roscosmos` | `International` | `Government` |
| `3` | `Intelsat` | `Luxembourg` | `Commercial` |

**Table: `ORBIT_TYPES` (3NF)**
| orbit_type_id (PK) | orbit_code | orbit_name | altitude_range_km |
| :--- | :--- | :--- | :--- |
| `1` | `LEO` | `Low Earth Orbit` | `160 - 2,000` |
| `2` | `MEO` | `Medium Earth Orbit` | `2,000 - 35,786` |
| `3` | `GEO` | `Geostationary Orbit` | `35,786` |

**Table: `SATELLITES` (3NF)**
| satellite_id (PK) | norad_id (UK) | sat_name | operator_id (FK) | orbit_type_id (FK) | perigee_km |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `1001` | `44713` | `STARLINK-1007` | `1` | `1` | `540` |
| `1002` | `25544` | `ISS (ZARYA)` | `2` | `1` | `418` |
| `1003` | `40258` | `INTELSAT 30` | `3` | `3` | `35786` |

---

## 3. Raw Field Mapping & Phase IV Cleaning Checklist

| Raw CSV Field Name | Target 3NF Table | Target Column Name | Action / Status | Phase IV Type Conversion & Cleaning Rule |
| :--- | :--- | :--- | :--- | :--- |
| `Current Official Name of Satellite` | `SATELLITES` | `satellite_name` | Mapped | `TRIM()` whitespace; text string. |
| `NORAD Number` | `SATELLITES` | `norad_id` | Mapped | Cast text/float to `NUMBER`; enforce `UNIQUE` constraint. |
| `Operator/Owner` | `OPERATORS` | `operator_name` | Mapped (Extracted) | Standardize naming variations; insert distinct values to generate `operator_id`. |
| `Country of Operator/Owner` | `OPERATORS` | `country` | Mapped (Extracted) | Standardize country names; map to `OPERATORS.country`. |
| `Users` | `OPERATORS` | `operator_type` | Mapped (Extracted) | Normalize (`Commercial`, `Government`, `Military`, `Civil`). |
| `Class of Orbit` | `ORBIT_TYPES` | `orbit_code` | Mapped (Extracted) | `TRIM()` & `UPPER()`; map to `orbit_type_id` foreign key. |
| `Perigee (km)` | `SATELLITES` | `perigee_km` | Mapped | Strip commas (`REPLACE(val, ',', '')`) and cast to `NUMBER`. |
| `Apogee (km)` | `SATELLITES` | `apogee_km` | Mapped | Strip commas and cast to `NUMBER`. |
| `Inclination (degrees)` | `SATELLITES` | `inclination_deg` | Mapped | Cast string to decimal `NUMBER`. |
| `Launch Mass (kg.)` | `SATELLITES` | `launch_mass_kg` | Mapped | Strip text units/commas; cast to `NUMBER` (allow `NULL`). |
| `Date of Launch` | `SATELLITES` | `launch_date` | Mapped | Parse string to `DATE` using `TO_DATE()`. |
| `Purpose` | `SATELLITES` | `mission_purpose` | Mapped | Retain concise mission category string. |
| `COSPAR Number` | — | — | **Dropped** | Redundant international designator; `norad_id` serves as primary catalog identifier. |
| `Expected Lifetime (yrs.)` | — | — | **Dropped** | Static estimate with >60% missing values; not required for conjunction risk calculation. |
| `Contractor` / `Launch Site` | — | — | **Dropped** | Out of scope for orbital debris tracking and ground station telemetry scheduling. |
| `Source` / `Comments` | — | — | **Dropped** | Unstructured reference URLs and footnotes not used in operational queries. |