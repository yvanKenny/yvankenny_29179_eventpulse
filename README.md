# EventPulse: Park Venue Booking without Double Booking

| | |
|---|---|
| **Student** | Yvan Kenny RUHUMURIZA |
| **Student ID** | 29179 |
| **Group** | Tuesday (tue) |
| **Course** | INSY 8311 Database Development with PL/SQL (Instructor: Eric Maniraguha) |
| **PDB** | `tue_29179_yvan_eventpulse_db` (admin user `yvan_admin`) |
| **Presentation** | [`docs/presentation/tue_29179_Yvan_EventPulse_presentation.pptx`](docs/presentation/tue_29179_Yvan_EventPulse_presentation.pptx) |

## Contents

1. [Problem and objectives](#1-problem-and-objectives)
2. [Data source](#2-data-source)
3. [Business process (Phase I)](#3-business-process-phase-i)
4. [Database design (Phases II and IV)](#4-database-design-phases-ii-and-iv)
5. [How to run, in order](#5-how-to-run-in-order)
6. [PL/SQL, triggers and security (Phases V and VI)](#6-plsql-triggers-and-security-phases-v-and-vi)
7. [Innovation (Phase VII)](#7-innovation-phase-vii)
8. [Data pipeline, challenges and future work](#8-data-pipeline-challenges-and-future-work)
9. [Repository structure](#9-repository-structure)
10. [References](#10-references)

---

## 1. Problem and objectives

**Problem statement.** The Chicago Park District gives permits for picnics, weddings, festivals, sports and filming in 1,923 park facilities, and every year thousands of organizers request them. The published permit data shows that the same facility is often booked by two different approved events on the same day: **6,782 facility-days** in the raw file, and, after cleaning, **5,471 approved exclusive reservations** that overlap another approved exclusive booking of the same facility (measured in the database by `10_validation.sql`). Nothing in the data stops a clash. Clerks check by hand, organizers find their grove already taken, and managers have no reliable picture of how busy each facility is, or of who changed a booking and when.

**Main objective.** Build an Oracle PL/SQL database that accepts a park booking only when the facility is free and changes are allowed that day, and that audits every attempt.

**Specific objectives**
1. Load and clean the real permit file into 9 normalised (3NF) tables with named constraints.
2. Refuse double bookings and invalid status changes with PL/SQL functions, procedures and packages.
3. Allow changes only on weekends that are not public holidays, audit every attempt, and give staff least-privilege roles.
4. Show the data and the rules live through a web booking desk, a dashboard and an audit monitor.

## 2. Data source

| | |
|---|---|
| **Dataset** | [Chicago Park District – Event Permits](https://www.kaggle.com/datasets/chicago/chicago-park-district-event-permits) on Kaggle, published by the City of Chicago (upstream: [data.cityofchicago.org, id `pk66-w54g`](https://data.cityofchicago.org/d/pk66-w54g)) |
| **Licence** | City of Chicago open data, free reuse under the Chicago Data Portal Terms of Use; the exact Kaggle licence line is in the dataset card |
| **Size** | 94,487 rows × 9 columns (about 16 MB CSV), reservations from 2012 to 2020 |
| **Raw file** | [`data/raw/chicago_park_event_permits_raw.csv`](data/raw) (never edited after a one-time anonymisation of requestor names by [`data/anonymise_raw.ps1`](data/anonymise_raw.ps1)) |
| **Dataset card** | [`data/dataset_card.md`](data/dataset_card.md): format, what one record is, anonymisation and 20 quality checks with counts |

## 3. Business process (Phase I)

- **Process:** *Event booking and attendance*, drawn as BPMN swimlanes with 5 lanes: Event Organizer, EventPulse System (Oracle DB), Attendee, Gate Staff and Manager / Analyst.
- **Diagram:** it has 4 decision gateways, and badges mark each data activity (C create, R retrieve, U update, D delete).
- **Modeling tool:** diagrams.net (draw.io).
- **Published diagram link:** `<paste the File > Publish > Link URL here>`
- **Files:** source [`eventpulse_business_process.drawio`](docs/business_process/eventpulse_business_process.drawio), [diagram PDF](docs/business_process/business_process_diagram.pdf), and [explanation PDF](docs/business_process/business_process_explanation.pdf).
- **Scope:** the real data covers the permit and venue-booking part of this process ("Venue free?"). Tickets, payments and gate check-in remain [future work](#future-work).

## 4. Database design (Phases II and IV)

![Physical ERD](docs/design/erd.png)

| Document | Content |
|---|---|
| [`docs/design/normalization.md`](docs/design/normalization.md) | UNF → 1NF → 2NF → 3NF on real rows; raw field → column mapping |
| [`docs/design/erd.png`](docs/design/erd.png) ([logical version](docs/design/erd_logical.png)) | Crow's-foot ERD with types, keys, FK names and ON DELETE rules |
| [`docs/design/data_dictionary.md`](docs/design/data_dictionary.md) | Every column, constraint, relationship, delete rule and index |

**3NF tables (9):** EVENT_CATEGORY, EVENT_TYPE, PARK, FACILITY, ORGANIZATION, REQUESTOR, PERMIT_STATUS, EVENT and RESERVATION. RESERVATION is the junction table between EVENT and FACILITY. The supporting tables are PERMIT_STATUS_TRANSITION (Phase V), HOLIDAYS and AUDIT_LOG (Phase VI), plus the work tables STG_PERMITS, CLEAN_LOG and TEST_LOG.

**Rows after loading.** 94,487 staged − 7,060 duplicate rows − 42 duplicate reservations = 87,385 reservations.

| EVENT_CATEGORY | EVENT_TYPE | PARK | FACILITY | ORGANIZATION | REQUESTOR | PERMIT_STATUS | EVENT | RESERVATION |
|---|---|---|---|---|---|---|---|---|
| 3 | 59 | 351 | 1,923 | 621 | 10,845 | 8 | 18,024 | 87,385 |

<details><summary>Cleaning log (13 steps, each logged in CLEAN_LOG)</summary>

| Step | Rule | Rows |
|---|---|---|
| 1 | Trim spaces | 0 |
| 2 | Delete exact duplicate rows | 7,060 |
| 3 | Organization `--` → NULL | 83,342 |
| 4 | Requestor `--` → `UNKNOWN` | 2 |
| 5 | Merge organization spelling variants | 3 |
| 6 | Park number text → NUMBER | 87,377 |
| 7 | Date text → DATE | 87,427 |
| 8 | Split Event Type into category + type | 87,427 |
| 9 | Extract `#nnn` order number | 48,779 |
| 10 | Flag `(Non-exclusive Use)` | 33,934 |
| 11 | Empty event name → `Unnamed event` | 13 |
| 12 | Status label → code | 87,427 |
| 13 | Delete duplicate reservations (keep latest end date) | 42 |

</details>

## 5. How to run, in order

Every script starts with a header comment (name, ID, group, project) and stops unless it is connected to the project PDB ([`database/_check_pdb.sql`](database/_check_pdb.sql)). Run them from the repository folder. **Never commit real passwords:** below they are shown as `<your_password>`.

```sql
-- ===== Phase III: PDB, user, tablespaces (as SYSDBA in the container root) =====
sqlplus / as sysdba
SQL> @database/setup/01_create_pdb.sql
SQL> @database/setup/02_create_user.sql
SQL> @database/setup/03_tablespaces.sql
SQL> @database/setup/04_archive_log.sql        -- type YES only on your own machine
SQL> @database/setup/05_verify.sql

-- ===== Phase IV: tables, load, validation (as the project user) =====
sqlplus yvan_admin/<your_password>@//localhost:1521/tue_29179_yvan_eventpulse_db
SQL> @database/ddl/01_create_tables.sql
SQL> @database/ddl/02_constraints.sql
SQL> @database/ddl/03_indexes.sql
SQL> @database/ddl/04_views.sql
SQL> @database/dml/05_staging_load.sql          -- first copy the CSV to C:\eventpulse_data (outside OneDrive); raw_dir points there
SQL> @database/dml/06_clean.sql
SQL> @database/dml/07_load_tables.sql
SQL> @database/tests/08_constraint_tests.sql
SQL> @database/tests/09_cascade_tests.sql
SQL> @database/tests/10_validation.sql
SQL> @queries/explain_plan_index.sql

-- ===== Phase V: PL/SQL objects, tests, analytics =====
SQL> @plsql/run_all.sql                         -- creates everything and runs the compile check
SQL> @tests/phase5/run_tests.sql                -- 80 tests, report from TEST_LOG
SQL> @plsql/analytics/01_rank_facilities_per_park.sql   -- then 02 to 05

-- ===== Phase VI: rule, triggers, audit, security =====
SQL> @plsql/triggers/run_all.sql                -- asks for the 3 staff passwords (not stored)
SQL> @tests/phase6/run_tests.sql
SQL> @tests/phase6/03_privilege_tests.sql
SQL> @queries/audit_log_queries.sql
SQL> @trace/trace_transactions.sql              -- then TKPROF, see trace/README.md
```

> From Phase VI on, the tables refuse changes on weekdays. Run the Phase IV load and the Phase V tests **before** `plsql/triggers/run_all.sql`, or on a weekend. Later tests use the owner-only test clock (`pkg_ep_clock`).

**Phase VII: innovation**

```bash
pip install -r innovation/requirements.txt
streamlit run innovation/app.py                 # log in as EP_CLERK01 / EP_MANAGER01 / EP_VIEWER01
```

## 6. PL/SQL, triggers and security (Phases V and VI)

Details: [`plsql/README.md`](plsql/README.md) (Phase V design and tests) and [`docs/phase6_report.pdf`](docs/phase6_report.pdf) (Phase VI).

| Kind | Object | What it does |
|---|---|---|
| Function | `fn_facility_is_free` | Y/N: does a period overlap an occupying booking of the facility? **The double-booking rule** |
| Function | `fn_get_facility_id`, `fn_booked_days`, `fn_requestor_approval_rate` | Lookup and calculations |
| Procedure | `prc_register_event` (OUT) | Creates the event, reusing requestor, organization and type |
| Procedure | `prc_request_reservation` (OUT) | Locks the facility `FOR UPDATE`, checks the dates and that the facility is free, then inserts behind a SAVEPOINT |
| Procedure | `prc_change_status` (OUT) | Only the status changes allowed by PERMIT_STATUS_TRANSITION |
| Procedure | `prc_next_free_start` (IN OUT) | Moves a wished start date to the next free slot |
| Package | `pkg_ep_const` | Constants and named exceptions (`PRAGMA EXCEPTION_INIT`, -20001 … -20009, -20100 …) |
| Package | `pkg_ep_booking` | `book_event` (all facilities or none); `expire_stale_requests` (explicit cursor + BULK COLLECT LIMIT + FORALL); `print_facility_calendar` |
| Analytics | 5 scripts | RANK, LAG, running SUM, NTILE, each answering a business question |
| Triggers | 9 statement triggers + `trg_reservation_compound` | No INSERT/UPDATE/DELETE Monday–Friday or on a holiday of the coming month; the compound trigger also re-checks double booking after the statement (no ORA-04091) |
| Audit | `AUDIT_LOG`, `pkg_ep_audit` | Every attempt (ALLOWED/DENIED), with user, time, table, operation and reason, written in an **autonomous transaction**; the log is append-only (-20102) |

**Security measures**
- **Rule enforcement:** every protected table has a statement trigger that calls `prc_check_dml_window`. It raises ORA-20100 with a clear message.
- **Auditing:** the DENIED row survives the failed statement because it is written autonomously. See [`queries/audit_log_queries.sql`](queries/audit_log_queries.sql).
- **Access control:** there are three roles (viewer, clerk, manager), and the three staff users have no table privileges, only EXECUTE on procedures and SELECT on views. The `ep_staff_profile` locks an account after 5 failed logins and makes passwords expire after 90 days.
- **SQL injection:** `prc_search_facilities` uses bind variables and a whitelisted ORDER BY. `tests/phase6/02_sql_injection.sql` compares it with an unsafe version.
- **Secrets:** passwords are typed at run time (`ACCEPT … HIDE`) and are never in the repository.

## 7. Innovation (Phase VII)

**A live booking desk, dashboard and audit monitor**, built with Python 3 + Streamlit + python-oracledb (thin mode). Full documentation and screenshots are in [`innovation/`](innovation/README.md).

- **Pages:**
  - Dashboard: KPIs, reservations per month with a year filter, busiest facilities, demand per permit type.
  - Public calendar.
  - *Book facilities*, which calls `pkg_ep_booking.book_event`.
  - *Find a free date*, which calls `prc_next_free_start`.
  - Injection-safe facility search, which calls `prc_search_facilities`.
  - Manager approvals, which call `prc_change_status`.
  - Audit monitor: denied attempts per user per day.
- **How it is secured:** the app logs in as a staff user with no table privileges, sends only bind variables, and stores no password. Every change goes through the PL/SQL procedures, so on a weekday the Phase VI trigger still refuses the app's booking, and the attempt appears in AUDIT_LOG under the staff user's name.
- **Option chosen:** user interface, with analytics dashboard and security monitoring. *(If your Phase 0 proposal named a different option, give the reason for the change here.)*

## 8. Data pipeline, challenges and future work

![Data pipeline](docs/pipeline/data_pipeline.png)

Drawn in draw.io: [`docs/pipeline/data_pipeline.drawio`](docs/pipeline/data_pipeline.drawio). The PNG is exported from it with `draw.io -x -f png -s 2 -b 20 -o data_pipeline.png data_pipeline.drawio`. The diagram reads from 1 to 8: data source → quality check and design → database → cleaning and loading → business logic → rules, security and auditing → innovation → final results.

### Challenges and how they were solved

| Challenge | Solution |
|---|---|
| The first open-data download links returned **403 Forbidden** | Used the City of Chicago's own dataset mirrored on Kaggle, and kept the publisher's metadata (`socrata_metadata.json`) |
| Real **names of private people** in the requestor column | Replaced them once with codes `REQ-nnnnn` before the file entered the repository; the original download is never committed |
| **Messy data:** 7,060 duplicate rows, `--` in 95 % of organizations, dates stored as text, category and type packed into one field, order numbers and "(Non-exclusive Use)" inside names | 13 logged cleaning steps in `06_clean.sql`, each with its row count in CLEAN_LOG |
| **ORA-04091 mutating table** when a row trigger reads RESERVATION | A compound trigger collects the ids per row and checks for double booking once, after the statement |
| A failed statement **rolled back its own audit row** | The audit package writes in an autonomous transaction |
| Testing a weekday rule on any day of the week | An owner-only test clock (`pkg_ep_clock`); simulated checks are flagged in AUDIT_LOG |
| PLS-00405: a subquery is not allowed as a PL/SQL argument | Select into a variable first, then pass the variable |
| Statement triggers fire once per FORALL iteration | Measured with SQL Trace + TKPROF and shown in the audit counts (`trace/README.md`) |

### Future work

- **Tickets, payments and gate check-in** from the Phase I process, so EventPulse covers the whole event day and not only the booking.
- **A nightly DBMS_SCHEDULER job** that runs `expire_stale_requests` and emails the manager the requests waiting too long, so stale bookings stop blocking venues.
- **A holiday calendar refreshed from an official source**, because the dates of Eid al-Fitr and Eid al-Adha are only estimates in advance.
- **An ORDS REST API** for a mobile app for organizers, and a map of the busiest parks.
- **A weekly refresh** from the Chicago Data Portal, so the dashboard follows new permits.

## 9. Repository structure

```
yvan_29179_eventPulse/
├── README.md
├── data/              raw/ (anonymised CSV + publisher metadata) · dataset_card.md · anonymise_raw.ps1
├── docs/
│   ├── research/      research_log.md
│   ├── proposal/      Phase 0 proposal
│   ├── business_process/  drawio source, diagram and explanation (PDF)
│   ├── design/        normalization.md · erd.png · erd_logical.png · data_dictionary.md
│   ├── pipeline/      data_pipeline.png · data_pipeline.drawio
│   ├── presentation/  tue_29179_Yvan_EventPulse_presentation.pptx · demo_script.md
│   └── phase6_report.pdf
├── database/          _check_pdb.sql · setup/ · ddl/ · dml/ · tests/
├── plsql/             functions/ · procedures/ · packages/ · analytics/ · triggers/
├── queries/           explain_plan_index.sql · audit_log_queries.sql
├── tests/             phase5/ · phase6/
├── trace/             trace_transactions.sql · TKPROF output
├── innovation/        README.md · app.py · requirements.txt · screenshots/
├── output/            full text output of the scripts and tests
└── screenshots/       SQL*Plus screenshots (.png) showing the PDB name
```

## 10. References

City of Chicago. (2020). *Chicago Park District – Event Permits* [Data set]. Chicago Data Portal. https://data.cityofchicago.org/d/pk66-w54g

Chicago. (n.d.). *Chicago Park District event permits* [Data set]. Kaggle. https://www.kaggle.com/datasets/chicago/chicago-park-district-event-permits

Oracle. (n.d.). *Oracle Database PL/SQL language reference*. Oracle Help Center. https://docs.oracle.com/en/database/oracle/oracle-database/21/lnpls/

Oracle. (n.d.). *Oracle Database SQL language reference*. Oracle Help Center. https://docs.oracle.com/en/database/oracle/oracle-database/21/sqlrf/

Oracle. (n.d.). *python-oracledb documentation*. https://python-oracledb.readthedocs.io/

Snowflake Inc. (n.d.). *Streamlit documentation*. https://docs.streamlit.io/

*(Add the research papers and report from [`docs/research/research_log.md`](docs/research/research_log.md) here, in APA format.)*
