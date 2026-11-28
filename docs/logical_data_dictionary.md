# Logical Data Dictionary

**Course:** INSY 8311 - Database Development with PL/SQL
**Student Name:** HEKIMA TOGEZE Constant
**Student ID:** 29136
**Notation:** Logical Design (Vendor-independent business types, keys, cardinality, and constraints)

---

## 1. Entity Relationship Summary (Crow's-Foot Notation)

* **`OPERATORS` (1) $\longrightarrow$ (0..\*) `SATELLITES`:** One operator owns or manages zero or many satellites; each satellite belongs to exactly one primary operator.
* **`ORBIT_TYPES` (1) $\longrightarrow$ (0..\*) `SATELLITES`:** One orbital regime classifies zero or many satellites; each satellite is assigned to exactly one primary orbit regime.
* **`SATELLITES` (1) $\longrightarrow$ (0..\*) `CONJUNCTION_EVENTS`:** One satellite can be involved in zero or many close-approach conjunction events; each conjunction event tracks one primary threatened satellite.
* **`CONJUNCTION_EVENTS` (1) $\longrightarrow$ (0..\*) `CONJUNCTION_ALERTS_LOG`:** One high-risk conjunction event can trigger zero or many automated alert log entries; each alert log belongs to exactly one conjunction event.
* **`SATELLITES` (1) $\longrightarrow$ (0..\*) `TELEMETRY_SCHEDULES` $\longleftarrow$ (1) `GROUND_STATIONS`:** Resolves the Many-to-Many tracking relationship; one satellite schedules many passes across ground stations, and one ground station hosts many passes for different satellites over non-overlapping time windows.

---

## 2. Table & Column Specifications

### Table 1: `OPERATORS`

Stores normalized organizations, space agencies, and commercial companies responsible for operating satellites.

| Column Name       | Key / Constraint   | Required | Unique | Business Meaning                                                                 |
| :---------------- | :----------------- | :------- | :----- | :------------------------------------------------------------------------------- |
| `operator_id`   | Primary Key (PK)   | Yes      | Yes    | System-generated unique identifier for each satellite operator.                  |
| `operator_name` | Alternate Key (UK) | Yes      | Yes    | Official standardized name of the space agency or commercial company.            |
| `country`       | —                 | Yes      | No     | Country or international consortium of registry for the operator.                |
| `operator_type` | —                 | Yes      | No     | Sector classification (`Commercial`, `Government`, `Military`, `Civil`). |

---

### Table 2: `ORBIT_TYPES`

Lookup table defining standard Earth orbital altitude regimes.

| Column Name           | Key / Constraint   | Required | Unique | Business Meaning                                                      |
| :-------------------- | :----------------- | :------- | :----- | :-------------------------------------------------------------------- |
| `orbit_type_id`     | Primary Key (PK)   | Yes      | Yes    | Unique identifier for the orbital regime category.                    |
| `orbit_code`        | Alternate Key (UK) | Yes      | Yes    | Standard aerospace abbreviation (`LEO`, `MEO`, `GEO`, `HEO`). |
| `orbit_name`        | —                 | Yes      | Yes    | Full descriptive name of the orbital regime (e.g., Low Earth Orbit).  |
| `altitude_range_km` | —                 | No       | No     | Typical altitude boundaries in kilometers above Earth's surface.      |

---

### Table 3: `SATELLITES`

Master catalog of active spacecraft tracked by the system.

| Column Name         | Key / Constraint   | Required | Unique | Business Meaning                                                         |
| :------------------ | :----------------- | :------- | :----- | :----------------------------------------------------------------------- |
| `satellite_id`    | Primary Key (PK)   | Yes      | Yes    | Internal surrogate primary key for the satellite record.                 |
| `norad_id`        | Alternate Key (UK) | Yes      | Yes    | Official 5-digit NORAD Satellite Catalog Number.                         |
| `satellite_name`  | —                 | Yes      | No     | Official designation or common name of the spacecraft.                   |
| `operator_id`     | Foreign Key (FK)   | Yes      | No     | References `OPERATORS(operator_id)` identifying the owner.             |
| `orbit_type_id`   | Foreign Key (FK)   | Yes      | No     | References `ORBIT_TYPES(orbit_type_id)` identifying the orbital class. |
| `perigee_km`      | —                 | Yes      | No     | Lowest orbital altitude point closest to Earth (in kilometers).          |
| `apogee_km`       | —                 | Yes      | No     | Highest orbital altitude point farthest from Earth (in kilometers).      |
| `inclination_deg` | —                 | No       | No     | Orbital tilt angle relative to Earth's equator (in degrees).             |
| `launch_mass_kg`  | —                 | No       | No     | Total mass of the satellite at launch (in kilograms).                    |
| `launch_date`     | —                 | No       | No     | Calendar date when the satellite was launched into orbit.                |
| `mission_purpose` | —                 | No       | No     | Primary operational function (e.g., Communications, Earth Observation).  |

---

### Table 4: `GROUND_STATIONS`

Physical Earth-based antenna facilities used to communicate with satellites and download telemetry.

| Column Name        | Key / Constraint   | Required | Unique | Business Meaning                                                          |
| :----------------- | :----------------- | :------- | :----- | :------------------------------------------------------------------------ |
| `station_id`     | Primary Key (PK)   | Yes      | Yes    | Unique identifier for each ground tracking station.                       |
| `station_code`   | Alternate Key (UK) | Yes      | Yes    | Short operational call-sign code for the antenna facility.                |
| `station_name`   | —                 | Yes      | No     | Full name of the ground station facility.                                 |
| `country`        | —                 | Yes      | No     | Host country where the ground antenna is physically located.              |
| `latitude`       | —                 | Yes      | No     | Geographic latitude coordinate of the antenna dish.                       |
| `longitude`      | —                 | Yes      | No     | Geographic longitude coordinate of the antenna dish.                      |
| `frequency_band` | —                 | Yes      | No     | Supported radio communication band (`S-Band`, `X-Band`, `Ka-Band`). |
| `status`         | —                 | Yes      | No     | Operational readiness state (`ACTIVE`, `MAINTENANCE`, `OFFLINE`).   |

---

### Table 5: `CONJUNCTION_EVENTS`

Records close-approach encounters between tracked active satellites and orbital debris or secondary objects.

| Column Name               | Key / Constraint | Required | Unique | Business Meaning                                                        |
| :------------------------ | :--------------- | :------- | :----- | :---------------------------------------------------------------------- |
| `event_id`              | Primary Key (PK) | Yes      | Yes    | Unique identifier for each predicted close-approach event.              |
| `satellite_id`          | Foreign Key (FK) | Yes      | No     | References `SATELLITES(satellite_id)` for the primary asset at risk.  |
| `secondary_object_name` | —               | Yes      | No     | Identifier or catalog name of the approaching debris or object.         |
| `tca_timestamp`         | —               | Yes      | No     | Time of Closest Approach (UTC timestamp when objects are nearest).      |
| `miss_distance_km`      | —               | Yes      | No     | Minimum predicted separation distance at closest approach (in km).      |
| `relative_velocity_kms` | —               | No       | No     | Closing speed between the two objects (in km per second).               |
| `collision_probability` | —               | No       | No     | Computed statistical probability of impact (0.0 to 1.0).                |
| `risk_severity`         | —               | Yes      | No     | Categorized threat level (`LOW`, `MEDIUM`, `HIGH`, `CRITICAL`). |

---

### Table 6: `TELEMETRY_SCHEDULES`

Associative entity managing scheduled communication passes between satellites and ground stations.

| Column Name         | Key / Constraint | Required | Unique | Business Meaning                                                       |
| :------------------ | :--------------- | :------- | :----- | :--------------------------------------------------------------------- |
| `schedule_id`     | Primary Key (PK) | Yes      | Yes    | Unique identifier for each scheduled tracking pass.                    |
| `satellite_id`    | Foreign Key (FK) | Yes      | No     | References `SATELLITES(satellite_id)` being tracked.                 |
| `station_id`      | Foreign Key (FK) | Yes      | No     | References `GROUND_STATIONS(station_id)` providing antenna coverage. |
| `window_start`    | —               | Yes      | No     | Scheduled start timestamp for antenna acquisition of signal.           |
| `window_end`      | —               | Yes      | No     | Scheduled end timestamp for antenna loss of signal.                    |
| `pass_priority`   | —               | Yes      | No     | Priority rank (`ROUTINE`, `URGENT`, `EMERGENCY`).                |
| `schedule_status` | —               | Yes      | No     | Current lifecycle state (`SCHEDULED`, `COMPLETED`, `CANCELLED`). |

---

### Table 7: `CONJUNCTION_ALERTS_LOG`

Automated audit table storing critical collision warnings generated by database triggers.

| Column Name             | Key / Constraint | Required | Unique | Business Meaning                                                                  |
| :---------------------- | :--------------- | :------- | :----- | :-------------------------------------------------------------------------------- |
| `alert_id`            | Primary Key (PK) | Yes      | Yes    | Unique identifier for each automated alert entry.                                 |
| `event_id`            | Foreign Key (FK) | Yes      | No     | References `CONJUNCTION_EVENTS(event_id)` that triggered the warning.           |
| `alert_timestamp`     | —               | Yes      | No     | Exact system timestamp when the high-risk alert was logged.                       |
| `severity_level`      | —               | Yes      | No     | Threat classification (`HIGH` or `CRITICAL`) at time of alert.                |
| `alert_message`       | —               | Yes      | No     | Automated summary message detailing miss distance and target asset.               |
| `acknowledged_status` | —               | Yes      | No     | Tracks whether an SOC analyst has reviewed the alert (`PENDING`, `REVIEWED`). |
