# EventPulse: normalisation from the raw file to 3NF (Phase II)

**Student:** Yvan Kenny RUHUMURIZA · **ID:** 29179 · **Group:** Tuesday · **Raw file:** `data/raw/chicago_park_event_permits_raw.csv`

All rows below are real rows of the raw file (requestors are anonymised). Surrogate key values (`event_id = 1`, …) are illustrative; Oracle assigns them in Phase IV.

## 0. Entities found in the data

| Entity | Comes from | Why it is a separate table |
|---|---|---|
| EVENT_CATEGORY | first half of *Event Type* (`Permit`, `Administrative Reservation`, `Venue Rental`) | repeated value; describes the type, not the event |
| EVENT_TYPE | second half of *Event Type* (`Athletic Event Level 5`, …) | repeated value (59 types over 94,487 rows) |
| PARK | *Park Number* | repeated value; the park owns many facilities |
| FACILITY | *Park/Facility Name* | the bookable venue; repeated on every reservation |
| ORGANIZATION | *Organization* | repeated value (623 names) |
| REQUESTOR | *Requestor* | repeated value (10,845 requestors); one requestor files many events |
| PERMIT_STATUS | *Permit Status* | repeated value (6 statuses) with its own meaning |
| EVENT | *Requestor + Organization + Event Type + Event Description* | one permitted event; repeated on each facility/day it reserves |
| RESERVATION | one raw row | junction table: one event reserves **many** facilities and one facility hosts **many** events (M:N) |

Later phases add two tables that do not come from the raw file: HOLIDAYS and AUDIT_LOG (Phase VI). That makes 9 tables from the data and 11 in all.

## 1. UNF: the permit as one record with a repeating group

The CSV is flat, but each event is really **one record with a repeating group of reservations**. The 3 rows of permit #26932 (raw lines 13926, 13928, 13969) are one event:

```json
{ "requestor": "REQ-00419", "organization": "Chicago Run",
  "event_type": "Permit - Athletic Event Level 5",
  "description": "Chicago Run Spring Fun Run #26932",
  "reservations": [
    { "park": 21, "facility": "Washington Picnic Grove 01", "start": "2019-06-01T00:00:00.000", "end": "2019-06-01T00:00:00.000", "status": "Approved" },
    { "park": 21, "facility": "Washington Picnic Grove 02", "start": "2019-06-01T00:00:00.000", "end": "2019-06-01T00:00:00.000", "status": "Approved" },
    { "park": 21, "facility": "Washington Picnic Grove 04", "start": "2019-06-01T00:00:00.000", "end": "2019-06-01T00:00:00.000", "status": "Approved" } ] }
```

UNF problems:
- a **repeating group** (the reservations list);
- **non-atomic values**:
  - *Event Type* holds a category and a type;
  - *Event Description* holds a name, a permit number (`#26932`) and sometimes a usage flag `(Non-exclusive Use)`;
  - dates are text with a time part that is always midnight;
- the placeholder `--` stands for "no value".

## 2. 1NF: one row per reservation, one value per column

**Dependency removed: the repeating group.** Each reservation becomes its own row and every column holds one atomic value. *Event Type* is split into `category` + `event_type`. The description is split into `event_name` + `order_number` + `exclusive_use`. Dates become real dates. `--` becomes NULL.

Key: (requestor, organization, event_type, event_name, order_number, facility, start_date).

| requestor | organization | category | event_type | event_name | order_number | park | facility | start_date | end_date | exclusive_use | status |
|---|---|---|---|---|---|---|---|---|---|---|---|
| REQ-00419 | Chicago Run | Permit | Athletic Event Level 5 | Chicago Run Spring Fun Run | 26932 | 21 | Washington Picnic Grove 01 | 2019-06-01 | 2019-06-01 | Y | Approved |
| REQ-00419 | Chicago Run | Permit | Athletic Event Level 5 | Chicago Run Spring Fun Run | 26932 | 21 | Washington Picnic Grove 02 | 2019-06-01 | 2019-06-01 | Y | Approved |
| REQ-00419 | Chicago Run | Permit | Athletic Event Level 5 | Chicago Run Spring Fun Run | 26932 | 21 | Washington Picnic Grove 04 | 2019-06-01 | 2019-06-01 | Y | Approved |
| REQ-01418 | NULL | Permit | Corporate Event Level 2 | UChicago Orientation | NULL | 1268 | Midway Grove S6 | 2019-09-25 | 2019-09-25 | Y | Approved |
| REQ-02013 | NULL | Permit | Media: Non-Commercial Photography | 90 Day Fiance Happily Ever After 7.21.19 | NULL | NULL | ALL LAKEFRONT | 2019-07-21 | 2019-07-21 | N | Approved |

The table is in 1NF but still very redundant: the event's name, type, category, organization and requestor are repeated on every facility row, and park 21 is repeated for every Washington facility.

## 3. 2NF: remove partial dependencies

A surrogate `event_id` now stands for the event part of the key (requestor, organization, event_type, event_name, order_number), so the 1NF key becomes (event_id, facility, start_date).

**Dependencies removed (partial dependencies):**
- `requestor`, `organization`, `category`, `event_type`, `event_name` and `order_number` depend only on `event_id`, not on the facility or the date. They move to **EVENT**.
- `park` depends only on `facility`. It moves to **FACILITY**.
- `end_date`, `exclusive_use` and `status` depend on the **whole** key (the same event can be exclusive on one day and non-exclusive on another; 31 events do this, and 22 events have different statuses on different rows). They stay in **RESERVATION**.

EVENT

| event_id | requestor | organization | category | event_type | event_name | order_number |
|---|---|---|---|---|---|---|
| 1 | REQ-00419 | Chicago Run | Permit | Athletic Event Level 5 | Chicago Run Spring Fun Run | 26932 |
| 2 | REQ-01418 | NULL | Permit | Corporate Event Level 2 | UChicago Orientation | NULL |
| 3 | REQ-02013 | NULL | Permit | Media: Non-Commercial Photography | 90 Day Fiance Happily Ever After 7.21.19 | NULL |

FACILITY

| facility | park |
|---|---|
| Washington Picnic Grove 01 | 21 |
| Washington Picnic Grove 02 | 21 |
| Midway Grove S6 | 1268 |
| ALL LAKEFRONT | NULL |

RESERVATION

| event_id | facility | start_date | end_date | exclusive_use | status |
|---|---|---|---|---|---|
| 1 | Washington Picnic Grove 01 | 2019-06-01 | 2019-06-01 | Y | Approved |
| 1 | Washington Picnic Grove 02 | 2019-06-01 | 2019-06-01 | Y | Approved |
| 1 | Washington Picnic Grove 04 | 2019-06-01 | 2019-06-01 | Y | Approved |
| 2 | Midway Grove S6 | 2019-09-25 | 2019-09-25 | Y | Approved |

## 4. 3NF: remove transitive dependencies

**Dependencies removed (transitive dependencies):**
- **EVENT: `event_id → event_type → category`.** The category depends on the type, not on the event. Types move to **EVENT_TYPE**, and category names (repeated for every type) move to **EVENT_CATEGORY**.
- **EVENT: `event_id → requestor → is_system_account`.** Facts about the applicant belong to the applicant. They move to **REQUESTOR**, which also records whether the requestor is a placeholder system account.
- **EVENT: `event_id → organization name`.** The organization is an entity in its own right that many events share, and its spelling must be stored once (this is how `Nike Inc` / `Nike, Inc` is merged). It moves to **ORGANIZATION**, referenced by key.
- **RESERVATION: `reservation → status → meaning, occupies_facility`.** The meaning of a status depends on the status, not on the reservation. It moves to **PERMIT_STATUS**.
- **FACILITY: `facility → park`.** The park is referenced by **PARK**, so a facility cannot point to a park number that does not exist.

Final 3NF tables (sample rows):

EVENT_CATEGORY

| category_id | category_name |
|---|---|
| 1 | Permit |
| 2 | Administrative Reservation |
| 3 | Venue Rental |

EVENT_TYPE

| event_type_id | category_id | type_name |
|---|---|---|
| 11 | 1 | Athletic Event Level 5 |
| 12 | 1 | Corporate Event Level 2 |
| 13 | 1 | Media: Non-Commercial Photography |
| 21 | 2 | Internal Hold PARKS |

REQUESTOR

| requestor_id | requestor_code | is_system_account |
|---|---|---|
| 419 | REQ-00419 | N |
| 1418 | REQ-01418 | N |
| 9001 | Permit Holder Account | Y |

ORGANIZATION

| organization_id | organization_name |
|---|---|
| 1 | Chicago Run |
| 2 | Nike Inc |

PARK

| park_id |
|---|
| 21 |
| 1268 |

FACILITY

| facility_id | facility_name | park_id |
|---|---|---|
| 1 | Washington Picnic Grove 01 | 21 |
| 2 | Washington Picnic Grove 02 | 21 |
| 3 | Washington Picnic Grove 04 | 21 |
| 4 | Midway Grove S6 | 1268 |
| 5 | ALL LAKEFRONT | NULL |

PERMIT_STATUS

| status_code | status_name | occupies_facility |
|---|---|---|
| APPROVED | Approved | Y |
| TENTATIVE | Tentative | Y |
| STAGE_DENIED | Stage Denied | N |

EVENT

| event_id | requestor_id | organization_id | event_type_id | event_name | order_number |
|---|---|---|---|---|---|
| 1 | 419 | 1 | 11 | Chicago Run Spring Fun Run | 26932 |
| 2 | 1418 | NULL | 12 | UChicago Orientation | NULL |

RESERVATION

| reservation_id | event_id | facility_id | start_date | end_date | exclusive_use | status_code |
|---|---|---|---|---|---|---|
| 1 | 1 | 1 | 2019-06-01 | 2019-06-01 | Y | APPROVED |
| 2 | 1 | 2 | 2019-06-01 | 2019-06-01 | Y | APPROVED |
| 3 | 1 | 3 | 2019-06-01 | 2019-06-01 | Y | APPROVED |
| 4 | 2 | 4 | 2019-09-25 | 2019-09-25 | Y | APPROVED |

Every non-key column now depends on the key, the whole key and nothing but the key. The only M:N relationship (EVENT ↔ FACILITY) is resolved by the junction table RESERVATION.

## 5. Field mapping and cleaning checklist (for Phase IV)

| Raw field | Target table.column | Conversion / cleaning |
|---|---|---|
| Requestor | REQUESTOR.requestor_code; EVENT.requestor_id | text as is; `--` → system requestor `UNKNOWN`; `Permit Holder Account`, `Place Holder Account`, `UNKNOWN` → `is_system_account = 'Y'` |
| Organization | ORGANIZATION.organization_name; EVENT.organization_id | `--` → NULL; trim; merge `Event 360 Inc.,` → `Event 360 Inc`, `Nike, Inc` → `Nike Inc` |
| Park Number | PARK.park_id; FACILITY.park_id | text → NUMBER; empty → NULL |
| Park/Facility Name | FACILITY.facility_name; RESERVATION.facility_id | trim |
| Reservation Start Date | RESERVATION.start_date | text → DATE: `TO_DATE(SUBSTR(x,1,10),'YYYY-MM-DD')` |
| Reservation End Date | RESERVATION.end_date | text → DATE (same format); for the 3 duplicate reservations keep the latest end date |
| Event Type | EVENT_CATEGORY.category_name; EVENT_TYPE.type_name; EVENT.event_type_id | split at the first ` - `; left part = category, right part = type |
| Event Description | EVENT.event_name | remove `#digits` and `(Non-exclusive Use)`, squeeze spaces, trim; empty → `Unnamed event` |
| Event Description | EVENT.order_number | `REGEXP_SUBSTR(x,'#(\d+)',1,1,NULL,1)` → NUMBER; NULL when absent |
| Event Description | RESERVATION.exclusive_use | `'N'` when the text contains `(Non-exclusive Use)`, else `'Y'` |
| Permit Status | PERMIT_STATUS.status_code; RESERVATION.status_code | upper case, spaces → `_` (`Waiting Decision` → `WAITING_DECISION`) |
| (whole row) | — | drop the 7,060 exact duplicate rows before loading |

No raw field is dropped. Two values are deliberately *not* stored: the `#` and `(Non-exclusive Use)` text inside the name, because they now live in their own columns.

## 6. In-class demo: one record end to end

Raw line 13926:
`REQ-00419,Chicago Run,21,Washington Picnic Grove 01,2019-06-01T00:00:00.000,2019-06-01T00:00:00.000,Permit - Athletic Event Level 5,Chicago Run Spring Fun Run #26932,Approved`

| Raw value | Ends up in |
|---|---|
| `REQ-00419` | REQUESTOR.requestor_code (row 419), referenced by EVENT.requestor_id |
| `Chicago Run` | ORGANIZATION.organization_name, referenced by EVENT.organization_id |
| `21` | PARK.park_id = 21, referenced by FACILITY.park_id |
| `Washington Picnic Grove 01` | FACILITY.facility_name, referenced by RESERVATION.facility_id |
| `2019-06-01T00:00:00.000` (×2) | RESERVATION.start_date and end_date = DATE '2019-06-01' |
| `Permit - Athletic Event Level 5` | EVENT_CATEGORY `Permit` + EVENT_TYPE `Athletic Event Level 5`, referenced by EVENT.event_type_id |
| `Chicago Run Spring Fun Run #26932` | EVENT.event_name `Chicago Run Spring Fun Run` + EVENT.order_number `26932`; no `(Non-exclusive Use)` → RESERVATION.exclusive_use `Y` |
| `Approved` | PERMIT_STATUS `APPROVED`, referenced by RESERVATION.status_code |
