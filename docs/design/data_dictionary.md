# EventPulse: data dictionary (logical Phase II + physical Phase IV)

**Student:** Yvan Kenny RUHUMURIZA · **ID:** 29179 · **Group:** Tuesday

Part A is the logical design (Phase II). Part B adds the Oracle data types, sizes, NULL rules, constraints and delete rules (Phase IV). PK = primary key, FK = foreign key. *Required* means a value must always be present; *Unique* means no two rows may share the value (or combination).

# Part A: logical design (Phase II)

## Tables from the raw data

### EVENT_CATEGORY: broad kind of booking (3 rows)
| Column | Meaning | Key | Required | Unique |
|---|---|---|---|---|
| category_id | Surrogate identifier of the category | PK | Yes | Yes |
| category_name | `Permit`, `Administrative Reservation` or `Venue Rental` | | Yes | Yes |

### EVENT_TYPE: permit type within a category (59 rows)
| Column | Meaning | Key | Required | Unique |
|---|---|---|---|---|
| event_type_id | Surrogate identifier of the type | PK | Yes | Yes |
| category_id | Category the type belongs to | FK → EVENT_CATEGORY | Yes | |
| type_name | Type label, e.g. `Athletic Event Level 5` | | Yes | Yes, together with category_id |

### PARK: park that owns facilities (351 rows)
| Column | Meaning | Key | Required | Unique |
|---|---|---|---|---|
| park_id | Chicago Park District park number (natural key from the data) | PK | Yes | Yes |

### FACILITY: bookable venue inside a park (1,923 rows)
| Column | Meaning | Key | Required | Unique |
|---|---|---|---|---|
| facility_id | Surrogate identifier of the facility | PK | Yes | Yes |
| facility_name | Name of the field, grove, beach, room or hall | | Yes | Yes |
| park_id | Park that owns the facility; empty for `ALL LAKEFRONT`, which spans many parks | FK → PARK | No | |

### ORGANIZATION: organization an event is held for (621 rows after merging variants)
| Column | Meaning | Key | Required | Unique |
|---|---|---|---|---|
| organization_id | Surrogate identifier | PK | Yes | Yes |
| organization_name | Cleaned organization name | | Yes | Yes |

### REQUESTOR: person or account that applies for permits (10,845 rows: 10,842 anonymised codes + 3 system accounts)
| Column | Meaning | Key | Required | Unique |
|---|---|---|---|---|
| requestor_id | Surrogate identifier | PK | Yes | Yes |
| requestor_code | Anonymised code (`REQ-00419`) or system account name | | Yes | Yes |
| is_system_account | `Y` for placeholder accounts (`Permit Holder Account`, `Place Holder Account`, `UNKNOWN`), else `N` | | Yes | |

### PERMIT_STATUS: life-cycle state of a reservation (8 rows: 6 found in the data + DENIED and CANCELLED from the publisher's metadata)
| Column | Meaning | Key | Required | Unique |
|---|---|---|---|---|
| status_code | Code: `APPROVED`, `TENTATIVE`, `ON_HOLD`, `WAITING_DECISION`, `COMPLETED`, `STAGE_DENIED` | PK | Yes | Yes |
| status_name | Label as in the raw data | | Yes | Yes |
| status_meaning | Explanation from the publisher's metadata | | No | |
| occupies_facility | `Y` when a reservation in this status keeps the facility busy (used by the double-booking rule); `N` for `STAGE_DENIED`, `DENIED`, `CANCELLED` | | Yes | |

### EVENT: one permitted event (18,024 rows after merging variants)
| Column | Meaning | Key | Required | Unique |
|---|---|---|---|---|
| event_id | Surrogate identifier | PK | Yes | Yes |
| requestor_id | Who applied | FK → REQUESTOR | Yes | Yes, together with organization_id, event_type_id, event_name, order_number |
| organization_id | Organization the event is for (most permits name none) | FK → ORGANIZATION | No | (part of the combination above) |
| event_type_id | Type of permit | FK → EVENT_TYPE | Yes | (part of the combination above) |
| event_name | Event name without permit number or usage flag | | Yes | (part of the combination above) |
| order_number | Park District permit order number taken from `#nnnnn`; not unique on its own (49 numbers cover more than one event) | | No | (part of the combination above) |

### RESERVATION: one event reserves one facility for a date range (87,385 rows); junction table EVENT ↔ FACILITY
| Column | Meaning | Key | Required | Unique |
|---|---|---|---|---|
| reservation_id | Surrogate identifier | PK | Yes | Yes |
| event_id | Event the facility is reserved for | FK → EVENT | Yes | Yes, together with facility_id and start_date |
| facility_id | Facility reserved | FK → FACILITY | Yes | (part of the combination above) |
| start_date | First day of the reservation | | Yes | (part of the combination above) |
| end_date | Last day; never before start_date | | Yes | |
| exclusive_use | `N` when the facility is shared (`(Non-exclusive Use)`), else `Y` | | Yes | |
| status_code | Current status of this reservation | FK → PERMIT_STATUS | Yes | |

## Tables added in later phases (not from the raw file)

| Table | Purpose | Phase |
|---|---|---|
| HOLIDAYS | Public holiday dates used by the weekday/holiday DML restriction | VI |
| AUDIT_LOG | User, date and time, table, operation and result (ALLOWED / DENIED) of every DML attempt | VI |

## Relationships (crow's-foot cardinality and optionality)

| Parent (one) | Child (many) | Parent side | Child side | Meaning |
|---|---|---|---|---|
| EVENT_CATEGORY | EVENT_TYPE | exactly one (mandatory) | zero or many | Each type belongs to one category; a category may have no types yet |
| EVENT_TYPE | EVENT | exactly one (mandatory) | zero or many | Each event has one type |
| PARK | FACILITY | zero or one (optional) | zero or many | A facility usually belongs to one park; `ALL LAKEFRONT` has none |
| REQUESTOR | EVENT | exactly one (mandatory) | one or many | Every event has an applicant; every stored requestor filed at least one event |
| ORGANIZATION | EVENT | zero or one (optional) | one or many | An event may be for one organization; every stored organization has at least one event |
| EVENT | RESERVATION | exactly one (mandatory) | one or many | An event exists because it reserves at least one facility |
| FACILITY | RESERVATION | exactly one (mandatory) | zero or many | A facility may never have been booked |
| PERMIT_STATUS | RESERVATION | exactly one (mandatory) | zero or many | Each reservation has one status |

The many-to-many relationship between EVENT and FACILITY is resolved by RESERVATION.

---

# Part B: physical design (Phase IV)

Schema owner `yvan_admin`, PDB `tue_29179_yvan_eventpulse_db`. Tables are stored in tablespace `eventpulse_data`; all primary-key, unique and secondary indexes in `eventpulse_idx`. Every constraint has a name (no `SYS_C…` names), and every constraint is `ENABLED VALIDATED`. Scripts: `database/ddl/01_create_tables.sql` (columns, NOT NULL, DEFAULT) and `02_constraints.sql` (PK, UQ, CK, FK).

**How sizes were chosen:** the longest cleaned value in the raw file, plus room for future data: requestor 21 → `VARCHAR2(30)`, organization 50 → `VARCHAR2(100)`, facility 40 → `VARCHAR2(100)`, type 40 → `VARCHAR2(60)`, event name 111 → `VARCHAR2(200)`, highest order number 9,025,550 → `NUMBER(8)`, highest park number 9,310 → `NUMBER(5)`. The longest reservation lasts 24 days.

**Surrogate keys** are `GENERATED ALWAYS AS IDENTITY`: Oracle assigns the number and nobody can type one in. Two tables keep a **natural key** because the value is already a stable, short code: `park.park_id` (the Park District's own park number) and `permit_status.status_code`.

## B1. Columns

### EVENT_CATEGORY: exists so a category name is stored once, not on 87k rows
| Column | Data type | NULL? | Default | Constraints | Why |
|---|---|---|---|---|---|
| category_id | NUMBER(3) identity | NOT NULL | generated | `pk_event_category` | Only 3 rows; 3 digits is plenty |
| category_name | VARCHAR2(40) | NOT NULL | | `uq_event_category_name`, `ck_event_category_name` (no leading/trailing spaces) | A category must have a name, and the same name twice would split reports |

### EVENT_TYPE: exists because the type name depends only on the type, not on the event
| Column | Data type | NULL? | Default | Constraints | Why |
|---|---|---|---|---|---|
| event_type_id | NUMBER(5) identity | NOT NULL | generated | `pk_event_type` | |
| category_id | NUMBER(3) | NOT NULL | | `fk_event_type_event_category` | A type cannot exist outside a category |
| type_name | VARCHAR2(60) | NOT NULL | | `uq_event_type_cat_name` (category_id, type_name) | The same label may in principle appear under two categories, but not twice in one |

### PARK: exists so that facilities can be grouped by park without repeating park data
| Column | Data type | NULL? | Default | Constraints | Why |
|---|---|---|---|---|---|
| park_id | NUMBER(5) | NOT NULL | | `pk_park`, `ck_park_park_id` (> 0) | The Park District number is the key; park numbers are positive |

### FACILITY: the thing that is actually booked; one row per field, grove, beach or room
| Column | Data type | NULL? | Default | Constraints | Why |
|---|---|---|---|---|---|
| facility_id | NUMBER(6) identity | NOT NULL | generated | `pk_facility` | |
| facility_name | VARCHAR2(100) | NOT NULL | | `uq_facility_name` | Staff search facilities by name, so names must be unique |
| park_id | NUMBER(5) | NULL allowed | | `fk_facility_park` (SET NULL) | `ALL LAKEFRONT` spans many parks, so it has no park |

### ORGANIZATION: an organization name depends only on the organization
| Column | Data type | NULL? | Default | Constraints | Why |
|---|---|---|---|---|---|
| organization_id | NUMBER(6) identity | NOT NULL | generated | `pk_organization` | |
| organization_name | VARCHAR2(100) | NOT NULL | | `uq_organization_name` | Spelling variants were merged during cleaning; the unique key stops new duplicates |

### REQUESTOR: the applicant, kept anonymous
| Column | Data type | NULL? | Default | Constraints | Why |
|---|---|---|---|---|---|
| requestor_id | NUMBER(6) identity | NOT NULL | generated | `pk_requestor` | |
| requestor_code | VARCHAR2(30) | NOT NULL | | `uq_requestor_code`, `ck_requestor_code` (real requestors must match `REQ-nnnnn`) | Privacy: the database itself refuses a real person's name |
| is_system_account | CHAR(1) | NOT NULL | `'N'` | `ck_requestor_is_system` (Y/N) | A new applicant is a real person unless stated otherwise |

### PERMIT_STATUS: a lookup, so that every reservation uses the same status spelling
| Column | Data type | NULL? | Default | Constraints | Why |
|---|---|---|---|---|---|
| status_code | VARCHAR2(20) | NOT NULL | | `pk_permit_status`, `ck_permit_status_code` (upper case) | `WAITING_DECISION` (16) is the longest |
| status_name | VARCHAR2(30) | NOT NULL | | `uq_permit_status_name` | |
| status_meaning | VARCHAR2(300) | NULL allowed | | | Explanation text, not needed by any rule |
| occupies_facility | CHAR(1) | NOT NULL | `'Y'` | `ck_permit_status_occupies` (Y/N) | Used by the Phase V double-booking check |

### EVENT: one permitted event
| Column | Data type | NULL? | Default | Constraints | Why |
|---|---|---|---|---|---|
| event_id | NUMBER(8) identity | NOT NULL | generated | `pk_event` | |
| requestor_id | NUMBER(6) | NOT NULL | | `fk_event_requestor` (NO ACTION) | Every event has an applicant |
| organization_id | NUMBER(6) | NULL allowed | | `fk_event_organization` (SET NULL) | 95% of permits name no organization |
| event_type_id | NUMBER(5) | NOT NULL | | `fk_event_event_type` (NO ACTION) | |
| event_name | VARCHAR2(200) | NOT NULL | | `ck_event_event_name` (trimmed) | Empty names were set to `Unnamed event` |
| order_number | NUMBER(8) | NULL allowed | | `ck_event_order_number` (> 0) | Only 48,779 of 87,427 rows carried a `#nnn` number |
| recorded_on | DATE | NOT NULL | `SYSDATE` | | When the row entered EventPulse (audit aid) |
| *(natural key)* | | | | `uq_event_natural_key` (requestor_id, organization_id, event_type_id, event_name, order_number) | Stops the same event being stored twice |

### RESERVATION: junction table EVENT ↔ FACILITY
| Column | Data type | NULL? | Default | Constraints | Why |
|---|---|---|---|---|---|
| reservation_id | NUMBER(9) identity | NOT NULL | generated | `pk_reservation` | Largest table; room for growth |
| event_id | NUMBER(8) | NOT NULL | | `fk_reservation_event` (CASCADE) | |
| facility_id | NUMBER(6) | NOT NULL | | `fk_reservation_facility` (NO ACTION) | |
| start_date | DATE | NOT NULL | | `ck_reservation_start_day` (whole day), `ck_reservation_start_date` (from 2012, at most 366 days long) | The source never has a time of day; data starts in 2012 |
| end_date | DATE | NOT NULL | | `ck_reservation_dates` (end ≥ start) | A booking cannot end before it begins |
| exclusive_use | CHAR(1) | NOT NULL | `'Y'` | `ck_reservation_exclusive` (Y/N) | A booking blocks the facility unless marked shared |
| status_code | VARCHAR2(20) | NOT NULL | `'TENTATIVE'` | `fk_reservation_permit_status` (NO ACTION) | A new application starts as Tentative |
| recorded_on | DATE | NOT NULL | `SYSDATE` | | |
| *(natural key)* | | | | `uq_reservation_event_fac_start` (event_id, facility_id, start_date) | One event cannot book the same facility twice for the same start day |

## B2. Referential actions: what each delete rule means

| Rule | What Oracle does when a parent row is deleted | When I use it |
|---|---|---|
| ON DELETE CASCADE | Deletes the child rows too, in the same statement | The child has no meaning without the parent (a reservation without its event) |
| ON DELETE SET NULL | Keeps the child rows and empties their foreign-key column | The child still matters on its own and the link is optional (the column must allow NULL) |
| NO ACTION (default) | Refuses the delete with ORA-02292 while child rows exist | The parent is history or reference data that must not vanish under existing records |
| *ON UPDATE CASCADE* | Not available in Oracle | Not needed: all keys are surrogate or stable codes that are never updated (see B4) |

## B3. Foreign-key decisions

| Foreign key | Child → parent | Rule | Reason |
|---|---|---|---|
| fk_reservation_event | RESERVATION → EVENT | **CASCADE** | If an event is removed (e.g. entered by mistake), its bookings mean nothing and must free the facilities |
| fk_facility_park | FACILITY → PARK | **SET NULL** | If a park number is retired or merged, its facilities still exist and keep their booking history |
| fk_event_organization | EVENT → ORGANIZATION | **SET NULL** | If an organization is removed, the event still happened; it becomes an event with no organization, as most events already are |
| fk_event_requestor | EVENT → REQUESTOR | NO ACTION | An applicant with permits on record must not disappear; their events would lose who is accountable |
| fk_event_event_type | EVENT → EVENT_TYPE | NO ACTION | Reference data: a type in use must stay, or the fees and rules of past permits are lost |
| fk_event_type_event_category | EVENT_TYPE → EVENT_CATEGORY | NO ACTION | Same reason: a category that still has types cannot go |
| fk_reservation_facility | RESERVATION → FACILITY | NO ACTION | A facility with bookings cannot be deleted; deleting it would silently erase booking history |
| fk_reservation_permit_status | RESERVATION → PERMIT_STATUS | NO ACTION | A status in use cannot be removed, or reservations would have no status |

Demonstrated on real rows in `database/tests/09_cascade_tests.sql` (event #26932, park 21, organization Chicago Run, requestor REQ-00419).

## B4. Key updates

Oracle has no ON UPDATE CASCADE, so EventPulse is designed so that keys never need to change. Every table except PARK and PERMIT_STATUS uses an identity surrogate key: the number has no meaning, so there is never a reason to edit it, and `GENERATED ALWAYS` makes Oracle refuse any attempt (ORA-32796). A name that changes (a facility renamed, an organization re-spelled) is an ordinary column update and every child row follows automatically, because children store the id, not the name. The two natural keys (park number, status code) are official codes; if one ever changed, the change would be done by inserting the new parent, moving the children with an UPDATE, then deleting the old parent.

## B5. Indexes (`database/ddl/03_indexes.sql`)

| Index | Columns | Type | Reason |
|---|---|---|---|
| idx_reservation_facility_dates | facility_id, start_date, end_date | composite | Double-booking check on every new booking; also covers the FK to FACILITY |
| idx_reservation_status_code | status_code | single | FK; "all tentative reservations" |
| idx_reservation_start_date | start_date | single | Monthly/yearly reports, calendar |
| idx_event_organization_id | organization_id | single | FK; needed by the SET NULL delete |
| idx_event_event_type_id | event_type_id | single | FK; reports per type |
| idx_facility_park_id | park_id | single | FK; needed by the SET NULL delete |
| idx_facility_upper_name | UPPER(facility_name) | function-based | Case-insensitive facility search |
| idx_event_upper_name | UPPER(event_name) | function-based | Case-insensitive event search |

The other three foreign keys (event_type.category_id, event.requestor_id, reservation.event_id) are the first column of a unique key, so its index already serves them. The before/after execution plan is in `queries/explain_plan_index.sql`.

## B6. Phase VI tables

### HOLIDAYS
| Column | Data type | NULL? | Default | Constraints | Why |
|---|---|---|---|---|---|
| holiday_id | NUMBER(5) identity | NOT NULL | generated | `pk_holidays` | |
| holiday_date | DATE | NOT NULL | | `uq_holidays_date`, `ck_holidays_day` (whole day) | For recurring holidays only day and month are used |
| holiday_name | VARCHAR2(80) | NOT NULL | | | Shown in the refusal message |
| is_recurring | CHAR(1) | NOT NULL | `'N'` | `ck_holidays_recurring` (Y/N) | `Y` = same date every year, so the table does not need refilling at year end |
| note | VARCHAR2(200) | NULL allowed | | | e.g. "expected date; confirm when announced" |

### AUDIT_LOG (append-only)
| Column | Data type | NULL? | Default | Why |
|---|---|---|---|---|
| audit_id | NUMBER(12) identity | NOT NULL | generated | `pk_audit_log` |
| db_user | VARCHAR2(128) | NOT NULL | `SESSION_USER` | who tried (EP_CLERK01, not the procedure owner) |
| os_user, client_host, client_module | VARCHAR2 | NULL allowed | `SYS_CONTEXT('USERENV',…)` | from where |
| action_time | TIMESTAMP | NOT NULL | `SYSTIMESTAMP` | when |
| checked_date | DATE | NOT NULL | | the day the rule was checked for |
| simulated | CHAR(1) | NOT NULL | `'N'` | `Y` when the owner's test clock was used |
| table_name | VARCHAR2(30) | NOT NULL | | |
| operation | VARCHAR2(6) | NOT NULL | | `ck_audit_log_operation`: INSERT / UPDATE / DELETE |
| result | VARCHAR2(7) | NOT NULL | | `ck_audit_log_result`: ALLOWED / DENIED |
| reason | VARCHAR2(400) | NULL allowed | | why it was refused (weekday, holiday name, double booking) |
| rows_affected | NUMBER | NULL allowed | | filled once by the compound trigger after the statement |

Phase V also added PERMIT_STATUS_TRANSITION (from_status, to_status; PK on both, both FK → PERMIT_STATUS) and TEST_LOG (recorded test results).