# EventPulse: Phase V PL/SQL development

**Student:** Yvan Kenny RUHUMURIZA · **ID:** 29179 · **Group:** Tuesday · **PDB:** `tue_29179_yvan_eventpulse_db`

## Objects, in the order they are created

| # | Script | Object | Kind | Parameters / returns |
|---|---|---|---|---|
| 00 | `00_setup_status_transition.sql` | PERMIT_STATUS_TRANSITION | table (20 allowed changes) | |
| 01 | `packages/01_pkg_ep_const.sql` | PKG_EP_CONST | package spec: constants, error numbers, 9 user-defined exceptions | |
| 02 | `functions/02_fn_get_facility_id.sql` | FN_GET_FACILITY_ID | function, **lookup** | IN name → facility id |
| 03 | `functions/03_fn_facility_is_free.sql` | FN_FACILITY_IS_FREE | function, **validation** | IN facility, start, end, exclusive, ignore-id → 'Y'/'N' |
| 04 | `functions/04_fn_booked_days.sql` | FN_BOOKED_DAYS | function, **calculation** | IN facility, from, to → days |
| 05 | `functions/05_fn_requestor_approval_rate.sql` | FN_REQUESTOR_APPROVAL_RATE | function, **calculation + lookup** | IN requestor code → % or NULL |
| 06 | `procedures/06_prc_register_event.sql` | PRC_REGISTER_EVENT | procedure | 6 × IN, **OUT** event id |
| 07 | `procedures/07_prc_request_reservation.sql` | PRC_REQUEST_RESERVATION | procedure | 5 × IN, **OUT** reservation id |
| 08 | `procedures/08_prc_change_status.sql` | PRC_CHANGE_STATUS | procedure | 2 × IN, **OUT** old status |
| 09 | `procedures/09_prc_next_free_start.sql` | PRC_NEXT_FREE_START | procedure | 3 × IN, **IN OUT** start date |
| 10 | `packages/10_pkg_ep_booking.sql` | PKG_EP_BOOKING | package spec + body | 3 public, 3 private subprograms |
| 99 | `99_compile_check.sql` | | proof that everything is VALID, no rows in USER_ERRORS | |

Run everything with `@plsql/run_all.sql`; analytics in `plsql/analytics/`; tests with `@tests/phase5/run_tests.sql`.

---

## Design questions

### 1. Which business problem does each subprogram solve, and why in the database?

| Subprogram | Business problem (Phase I process step) |
|---|---|
| fn_get_facility_id | Staff type a facility's name; the tables store ids. Finds the facility whatever the letter case or spacing. |
| fn_facility_is_free | The **double booking** found in the data (Phase II: 6,782 approved facility-days with more than one event). It is the "Venue free?" gateway. |
| fn_booked_days | "How busy was this facility in June?", counting only the days inside the period. |
| fn_requestor_approval_rate | The permit officer sees an applicant's track record before deciding. |
| prc_register_event | "Submit permit request": records the event and creates the organization the first time it appears. |
| prc_request_reservation | "Reserve venue": books one facility only if the dates are valid and it is free. |
| prc_change_status | "Approve / deny": moves a reservation only along allowed paths, and re-checks the venue on approval. |
| prc_next_free_start | The "No" branch of "Venue free?": instead of only refusing, offers the first free date. |
| pkg_ep_booking.book_event | A race that needs 3 groves must get all 3 or none. |
| pkg_ep_booking.expire_stale_requests | 12,164 reservations in the data are still Tentative/On Hold/Waiting although the event is long over; they block nothing useful and distort reports. |
| pkg_ep_booking.print_facility_calendar | The desk's view of one facility over a period. |

**Why in the database:** the double-booking rule must hold for *every* way data arrives: the booking screen, the Phase VII app, a SQL*Plus script, a future import. If the rule lived in one application, any other path could skip it, which is exactly how the overlaps in the real data happened. In the database the rule runs next to the data, inside the same transaction, with the row lock that stops two clerks booking the same grove at the same moment (`SELECT … FOR UPDATE` in prc_request_reservation). It is also written once instead of once per application.

### 2. How will the code keep working if a column's type or size changes?

Every parameter and variable that holds a column value is declared with `%TYPE` (`facility.facility_name%TYPE`, `reservation.status_code%TYPE`), and whole rows with `%ROWTYPE` (`v_res reservation%ROWTYPE` in prc_change_status; `c_calendar%ROWTYPE` in the package). If `facility_name` grows from 100 to 150 characters, Oracle marks the dependent objects invalid and recompiles them on next use with the new size; no line of code changes. `99_compile_check.sql` recompiles the schema and proves all objects are VALID again.

### 3. Which values might change, and how are they kept out of the code?

| Value | Where it lives |
|---|---|
| Which status may follow which | table PERMIT_STATUS_TRANSITION: a new rule is an INSERT, no recompilation |
| Whether a status keeps the facility busy | column PERMIT_STATUS.occupies_facility (Phase IV) |
| Status codes, longest booking (366 days), search window (365 days), bulk batch size (1,000), Y/N flags | constants in PKG_EP_CONST (`gc_max_span_days`, `gc_bulk_limit`…) |
| Error numbers | constants `gc_err_…` in PKG_EP_CONST, bound to named exceptions |

No subprogram contains `'APPROVED'` or `366` as a literal; it uses `pkg_ep_const.gc_status_approved` and `pkg_ep_const.gc_max_span_days`.

### 4. Which Oracle errors can each subprogram raise, and how do users see them?

Every expected problem has its own number and a named exception in PKG_EP_CONST (raised with `RAISE_APPLICATION_ERROR`, caught by name with `PRAGMA EXCEPTION_INIT`). Predefined Oracle exceptions are translated into a sentence that tells the user what to do:

| Number | Exception | Raised when | Predefined error translated |
|---|---|---|---|
| -20001 | e_facility_not_found | facility name/id unknown | NO_DATA_FOUND |
| -20002 | e_invalid_dates | missing dates, end before start, start in the past, longer than 367 days | |
| -20003 | e_facility_busy | the facility is taken on those dates | |
| -20004 | e_invalid_status | status code does not exist | NO_DATA_FOUND |
| -20005 | e_bad_transition | e.g. COMPLETED → TENTATIVE; the message lists the allowed statuses | |
| -20006 | e_not_found | event, reservation, requestor or type unknown | NO_DATA_FOUND |
| -20007 | e_duplicate | same event registered or same facility booked twice | DUP_VAL_ON_INDEX (ORA-00001) |
| -20008 | e_invalid_input | blank name, order number ≤ 0, flag not Y/N, empty list | |
| -20009 | e_no_free_date | nothing free in the search window | |
| -20099 | (WHEN OTHERS) | anything unexpected: the Oracle text is kept for the DBA | ORA-12899, VALUE_ERROR, TOO_MANY_ROWS… |

Example: instead of `ORA-00001: unique constraint (YVAN_ADMIN.UQ_RESERVATION_EVENT_FAC_START) violated` the user reads *"Event 18025 already has Washington Picnic Grove 01 starting on 2028-01-15."* The package's private `user_message` strips the `ORA-2000n:` prefix when it reports to the screen.

### 5. Where does COMMIT happen?

**In the caller, never inside the procedures.** A procedure does one step; only the caller knows whether that step is the whole job. `book_event` calls prc_register_event once and prc_request_reservation three times. If prc_request_reservation committed, a failure on the third grove would leave an event with two groves saved, which is the half-booking the package exists to prevent. So:

- each data-changing subprogram starts with a `SAVEPOINT` and on error does `ROLLBACK TO` that savepoint, so a failed call leaves no trace even when the caller catches the error and continues (test P09);
- `book_event` and `expire_stale_requests` use their own savepoint to make all steps / all batches one unit (tests K04, T03);
- the screen or the nightly job issues `COMMIT` once the whole job succeeded (test T04).

The only COMMIT inside a subprogram is in `prc_test_record`, which is an **autonomous transaction**: it saves the test result even when the test itself is rolled back.

### 6. What does each window-function result tell the business?

| File | Window function | Question | Decision |
|---|---|---|---|
| `analytics/01_rank_facilities_per_park.sql` | RANK, RATIO_TO_REPORT | Which facilities carry each park's bookings? | Maintenance priority; which second facility to offer when the first is full |
| `analytics/02_year_over_year_by_category.sql` | LAG | Is demand per category growing or shrinking? | Officer staffing per category; price/process review of falling categories |
| `analytics/03_running_total_by_month.sql` | SUM … OVER (running), AVG moving | When is the season, and when is half the year's demand reached? | When to hire seasonal staff, when to open applications |
| `analytics/04_double_booking_lag.sql` | LAG on end dates | Which venues were promised twice? | Where to enforce fn_facility_is_free first; permits to review |
| `analytics/05_requestor_segments.sql` | NTILE, DENSE_RANK | Do a few repeat applicants make most bookings? | A fast-track/season permit for reliable repeat applicants |

Each file's header explains how to read the result. **Observed results** (fill in after running, from `screenshots/phase5_analytics_*.txt`):

| Analysis | What the output showed |
|---|---|
| 01 | `<e.g. in park NN, facility X holds NN % of the park's 2019 bookings>` |
| 02 | `<growth/decline per category, the 2020 drop>` |
| 03 | `<peak months; month where 50 % is passed>` |
| 04 | `<top venues by overlaps>` |
| 05 | `<share of bookings held by quartile 1>` |

### 7. How do I prove every object compiled?

Every script ends with `SHOW ERRORS`. `99_compile_check.sql` recompiles the schema, lists every procedure, function and package with its `STATUS` from `USER_OBJECTS` (all must be `VALID`), shows that `USER_ERRORS` returns no rows, lists the package's public subprograms from `USER_PROCEDURES` (the private ones do not appear), and lists every parameter with its mode (IN / OUT / IN OUT) from `USER_ARGUMENTS`. Output: `screenshots/phase5_compile_check.txt`.

### 8. Naming convention

| Object | Convention | Example |
|---|---|---|
| Procedure | `prc_<verb>_<noun>` | prc_request_reservation |
| Function | `fn_<what it returns>` | fn_booked_days |
| Package | `pkg_ep_<area>` | pkg_ep_booking |
| Cursor | `c_<content>`, cursor parameters `cp_` | c_stale (cp_as_of) |
| Exception | `e_<problem>` | e_facility_busy |
| Constant | `gc_<name>` (global constant) | gc_max_span_days |
| Parameter | `p_<name>` | p_start_date |
| Local variable | `v_<name>` | v_facility_id |
| Collection type | `t_<content>` | t_facility_names |
| Savepoint | `sp_<subprogram>` | sp_book_event |

A convention matters because a reader sees at once what a name is: `p_start_date` is input from the caller, `v_start` is the procedure's own copy, `gc_…` can never change at run time. It also prevents a classic PL/SQL bug: a parameter called `facility_id` inside `WHERE facility_id = facility_id` compares the column with itself and matches every row; `p_facility_id` cannot be confused with the column.

---

## Testing questions

Tests: `tests/phase5/01`–`04`. Every result is stored in table **TEST_LOG** (test id, subprogram, kind, input, **expected**, **actual**, PASS/FAIL) and printed by `05_test_report.sql` to `screenshots/phase5_test_report.txt`.

1. **Normal inputs that should succeed:** e.g. F01 the real facility name returns its id; F17 `fn_booked_days` on June 2019 equals an independent day-by-day count of the real data; F19 the approval rate of REQ-00419 equals a separate SQL calculation; R01 a free booking becomes TENTATIVE; S01/S02 TENTATIVE → APPROVED → COMPLETED; K01 a 3-facility booking makes 3 reservations; K05 the expiry job cancels exactly as many requests as a count made just before.
2. **Edge cases on the boundaries:** a booking that starts on the last booked day (F07 busy) versus the day after (F08 free); two shared bookings on one day (F09, R08 allowed) versus an exclusive one over a shared one (F10 refused); a booking checking itself (F11); start = today (R02 allowed); exactly 366 days (R03 allowed) versus 367 (R04 refused); a period that cuts a booking (F15); a requestor with no history (F21 returns NULL, not 0); running the expiry job twice (K07 second run finds 0); a period with no bookings (K12); input in another letter case or with extra spaces (F02, F20, P02, P03, S06).
3. **Invalid inputs that must be rejected:** every `INVALID` row in TEST_LOG names the error it must raise (ORA-20001 … ORA-20009), and the test passes only if exactly that error comes back; K15 shows a private package subprogram cannot be called from outside (ORA-06550, PLS-00302).
4. **How tests are recorded:** `prc_test_record` stores expected and actual side by side and computes PASS/FAIL itself (no manual judging); because it is an autonomous transaction the record survives the `ROLLBACK` that cleans up each test. Test bookings are placed 400+ days in the future where the 2012–2020 data has nothing, so expected answers are exact.
5. **Proof that a failed transaction leaves data unchanged:** P09 (organization inserted, then the event insert fails: the organization is gone), K04 (3-facility booking where the third is busy: event and reservation counts identical before and after), T03 in `04_test_transactions.sql` (counts printed before/after for the screenshot), T01 (SAVEPOINT keeps step 1 and undoes step 2) and T04 (after COMMIT a ROLLBACK can no longer undo the booking). The script prints the event/reservation/organization counts at the start and at the end; they must be equal.

> Run the Phase V tests **before** the Phase VI trigger that blocks inserts on weekdays and holidays is created, or run them on a weekend.
