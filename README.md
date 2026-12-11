# EventPulse - Smart Event Resource and Attendance Analytics System

**Student:** Yvan Kenny Ruhumuriza
**Student ID:29179
**Course:** INSY 8311 - Database Development with PL/SQL (AUCA, 2026-2027 Semester I)
**Instructor:** Eric Maniraguha

---

## Problem statement
Public programs divisions run thousands of one-off events every year: concerts, movie nights, fitness classes, dance and sports events. Requests, approvals, resource bookings and attendance counts are often kept in separate emails and spreadsheets. The result is the same equipment or venue booked twice, attendance counted inconsistently, and managers who can't tell which event types, locations or audiences actually draw people. Resources keep going to events that underperform.

## Objectives
**Main objective:** Build an Oracle database with PL/SQL that controls the special-event lifecycle, from request to attendance, and turns attendance into planning analytics.

**Specific objectives:**
1. Store events, locations, resources, allocations and attendance in a normalized (3NF) database loaded with real NYC Parks event data.
2. Enforce business rules in PL/SQL: no double-booking of resources, no unapproved events, no attendance recorded for events that did not take place.
3. Audit every change and block restricted operations with triggers.
4. Provide attendance and resource-use analytics (actual vs expected attendance, by event type, borough, location, audience and month).

## Data source
**NYC Parks - Public Programs Division Special Events** (NYC Open Data)
https://data.cityofnewyork.us/Recreation/Public-Programs-Division-Special-Events/6v4b-5gp4
The dataset holds about 19,000 one-off events facilitated by NYC Parks' Public Programs division, with event category, date, location, attendance, audience and the source of each attendance count. It is public open data and contains no personal information.
Supporting data that the dataset does not include (resources, allocations, approvals, staff roles) will be generated as realistic sample data.

## Innovation
**Option:** Analytics dashboard
**Tool:** [Power BI - change this if your Phase 0 proposal named another option or tool]
A live dashboard connected to the Oracle database shows attendance trends, actual vs expected attendance, top event types and boroughs, and resource use. All rules stay in PL/SQL; the dashboard only reads the data.

## Planned tables
| Table | Purpose |
|---|---|
| EVENT_TYPE | Categories (concert, movie, fitness, dance, sports...) |
| LOCATION | Park / venue and borough |
| EVENT | Each event: type, location, date and time, audience, expected attendance, status |
| APP_USER | System users and their role (coordinator, manager, resource manager, field staff); no real personal data |
| APPROVAL | Manager decision on each event request, with reason |
| RESOURCE | Staff teams, equipment and venues that can be booked |
| RESOURCE_ALLOCATION | Which resource is booked for which event and time slot |
| ATTENDANCE | Recorded attendance count, audience group and counting source |
| AUDIT_LOG | Who did what, when, and whether it was allowed or denied |
| HOLIDAY | Public holidays used by the restriction rule |
| EVENT_ARCHIVE | Old completed events moved out of EVENT |

## Planned PL/SQL features
| Feature | Where it is used |
|---|---|
| Procedures | `submit_event`, `approve_event`, `allocate_resource`, `record_attendance`, `cancel_event` |
| Functions | `fn_attendance_rate(event_id)` returns actual vs expected; `fn_is_resource_free(resource_id, date)` |
| Cursors | Loop through completed events to build the monthly attendance summary; loop through allocations to release them on cancellation |
| Packages | `pkg_event_mgmt` (event lifecycle) and `pkg_analytics` (reports) |
| Triggers | Block allocating a resource that is already booked for the same slot; block attendance on an event that is not SCHEDULED; write every change to AUDIT_LOG |
| Restriction rule | Block INSERT/UPDATE/DELETE on weekdays and public holidays, and log the denied attempts |
| Exceptions | Custom errors for double booking, invalid status change and negative attendance |
| Window functions | Rank event types and boroughs by attendance; running totals per month |

---

## Phase I - Business Process Modeling

### Selected business process
**Special Event Lifecycle - from event request to attendance analysis.**

An Event Coordinator submits an event request. EventPulse validates it and checks for location and date conflicts. The Event Manager approves or rejects it using past attendance. The Resource Manager checks availability and allocates staff, equipment and venue. Field Staff run the event and record attendance; if the event is cancelled, its resources are released instead. EventPulse then closes the event and produces the attendance and resource analytics that Management uses for planning.

**Actors (swimlanes):** Event Coordinator, EventPulse System, Event Manager, Resource Manager, Field Staff, Management.

**Data activities marked on the diagram:** [C] Create, [R] Retrieve, [U] Update, [D] Delete/Archive.

### Modeling tool
diagrams.net (draw.io), BPMN 2.0 with swimlanes

### Published diagram link
[EventPulse business process diagram](PASTE-YOUR-DRAWIO-PUBLISHED-LINK-HERE)

### Supporting documents
- [Business process diagram (PDF)](docs/business_process/business_process_diagram.pdf)
- [Business process explanation (PDF)](docs/business_process/business_process_explanation.pdf)

---

## Repository structure
```
yvan_[studentID]_eventPulse/
├── README.md
├── data/
├── docs/
│   ├── research/
│   │   └── research_log.md
│   ├── proposal/
│   ├── presentation/
│   └── business_process/
│       ├── business_process_diagram.pdf
│       └── business_process_explanation.pdf
```

## References
- City of New York. (2026). *Public Programs Division Special Events* [Data set]. NYC Open Data. https://data.cityofnewyork.us/Recreation/Public-Programs-Division-Special-Events/6v4b-5gp4
