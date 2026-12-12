# Live demonstration and defence script (Phase VII, Tasks 4 and 6)

**Yvan Kenny RUHUMURIZA · 29179 · Tuesday group · EventPulse · PDB `tue_29179_yvan_eventpulse_db`**

The steps follow the order in the brief. Rehearse them on your own PDB the day before the exam. A step may print something different from what is written here. In that case, the database is right: find out why before the exam.

Have open before you start:
- **Window 1:** the GitHub repository (README).
- **Window 2:** SQL Developer or SQL*Plus as `yvan_admin`.
- **Window 3:** a terminal with the virtual environment active (`.venv\Scripts\activate`).
- **Window 4:** the slides.

---

## 1. Repository and README (about 1 min)

Open the repository and scroll the README: identity, problem, ERD, how to run, pipeline. Open `innovation/` and `docs/pipeline/data_pipeline.png`.

## 2. Connect and show the PDB name (about 30 s)

```sql
sqlplus yvan_admin/<your_password>@//localhost:1521/tue_29179_yvan_eventpulse_db

SELECT SYS_CONTEXT('USERENV','CON_NAME') AS pdb, USER AS connected_user,
       TO_CHAR(SYSDATE,'Dy YYYY-MM-DD HH24:MI','NLS_DATE_LANGUAGE=ENGLISH') AS now
  FROM dual;
SELECT table_name, num_rows FROM user_tables ORDER BY table_name;
```

## 3. One procedure and one function, and the result in the tables (about 2 min)

The rule allows changes only on weekends. To show a successful insert on any exam day, the owner sets the test clock to a Saturday. This is the documented Phase VI test clock, and only `yvan_admin` can use it. The audit row is then marked `simulated = 'Y'`.

```sql
SET SERVEROUTPUT ON
-- Saturday, not a holiday (never put a comment after EXEC on the same line)
EXEC pkg_ep_clock.set_test_date(DATE '2026-12-12')

-- function: is the grove free on 12 June 2027?
SELECT fn_facility_is_free(fn_get_facility_id('Washington Picnic Grove 01'),
                           DATE '2027-06-12', DATE '2027-06-12') AS is_free FROM dual;

-- procedure: register an event and reserve the grove
VARIABLE ev  NUMBER
VARIABLE res NUMBER
EXEC prc_register_event('REQ-00124', NULL, 'Permit', 'Promotions', 'Defence demo picnic', NULL, :ev)
EXEC prc_request_reservation(:ev, 'Washington Picnic Grove 01', DATE '2027-06-12', DATE '2027-06-12', 'Y', :res)
PRINT ev res

-- the result in the tables
SELECT reservation_id, start_date, facility_name, event_name, status_name
  FROM vw_reservation_details WHERE reservation_id = :res;

-- the same function now says the grove is taken, and a second booking is refused (ORA-20003)
SELECT fn_facility_is_free(fn_get_facility_id('Washington Picnic Grove 01'),
                           DATE '2027-06-12', DATE '2027-06-12') AS is_free FROM dual;
EXEC prc_request_reservation(:ev, 'Washington Picnic Grove 01', DATE '2027-06-12', DATE '2027-06-12', 'Y', :res)

-- keep the real data clean (the audit rows stay: they are autonomous)
ROLLBACK;
```

## 4. A denied action and the audit log (Task 4: rule enforcement and auditing, about 2 min)

```sql
-- Monday (or skip this line if today really is a weekday)
EXEC pkg_ep_clock.set_test_date(DATE '2026-12-14')
EXEC prc_register_event('REQ-00124', NULL, 'Permit', 'Promotions', 'Weekday attempt', NULL, :ev)
-- ORA-20100: INSERT on EVENT refused: Monday 2026-12-14 is a weekday. Changes are allowed only on
--            Saturdays and Sundays that are not public holidays.

-- a direct UPDATE is refused too
UPDATE reservation SET exclusive_use = 'N' WHERE reservation_id = 1;

EXEC pkg_ep_clock.clear_test_date

SELECT audit_id, db_user, action_time, TO_CHAR(checked_date,'Dy YYYY-MM-DD') AS checked_day,
       simulated, table_name, operation, result, reason
  FROM audit_log ORDER BY audit_id DESC FETCH FIRST 5 ROWS ONLY;
```

Point at the DENIED rows: user, date, table, operation, result and reason, even though the statements failed. Explain that `pkg_ep_audit.log_attempt` is an **autonomous transaction** (`plsql/triggers/05_pkg_ep_audit.sql`). Then show that the log cannot be edited:

```sql
-- ORA-20102: the audit log is append-only
DELETE FROM audit_log WHERE ROWNUM = 1;
```

## 5. Access control (Task 4, about 1 min)

```sql
CONNECT ep_viewer01/<viewer_password>@//localhost:1521/tue_29179_yvan_eventpulse_db
-- works: granted through ep_viewer_role
SELECT COUNT(*) FROM yvan_admin.vw_public_calendar;
-- ORA-00942: no privilege on the table
SELECT COUNT(*) FROM yvan_admin.reservation;
-- PLS-00201: only managers may approve
EXEC yvan_admin.prc_change_status(1, 'APPROVED', :res)
```

Code to show: `plsql/triggers/11_security_roles_users.sql` (roles, profile, and the final query proving that nobody but the owner has INSERT/UPDATE/DELETE).

## 6. SQL injection (Task 4, about 1 min)

```sql
@tests/phase6/02_sql_injection.sql
```

The unsafe version, which concatenates the text into SQL, returns every facility. `prc_search_facilities` returns 0 rows for `x' OR '1'='1' --`, because the text is a **bind variable** (`:b_name`) and the sort column comes from a whitelist (`NAME`/`PARK`/`ID`). Code to show: `plsql/triggers/10_prc_search_facilities.sql`.

## 7. Innovation live (Task 4: innovation security, about 4 min)

```bash
streamlit run innovation/app.py
```

1. Log in as **EP_VIEWER01**: the sidebar shows the PDB and the user. Only Dashboard and Public calendar are available. Change the year filter.
2. Log in as **EP_CLERK01** → *Book facilities* → choose two Washington Picnic Groves and press **Book**.
   - On a weekday: the red message is the trigger's ORA-20100. *"The app has no INSERT privilege at all. It called `pkg_ep_booking.book_event`, and the trigger refused it."*
   - On a weekend: the booking is saved. Book the same grove again, and the database refuses the double booking.
3. *Facility search*: type `x' OR '1'='1' --`. The result is 0 facilities.
4. Log in as **EP_MANAGER01** → *Audit monitor*: the clerk's DENIED row, with `client_module = EventPulse Streamlit`.

Innovation security in one sentence: *the app logs in as a least-privilege staff user, sends only bind variables, stores no password, and can only call the same procedures, so every trigger and audit still applies.*

## 8. Pipeline and questions

Show slide 9 (`docs/pipeline/data_pipeline.png`) and go through the stages from 1 to 8. Questions you should be ready for:

| Likely question | Where the answer is |
|---|---|
| Why a compound trigger? | `plsql/triggers/08_trg_reservation_compound.sql`: reading RESERVATION in a row trigger raises ORA-04091 |
| Why is the audit write autonomous? | Without it, the ROLLBACK that the error causes would erase the DENIED row |
| How do you find the next free date? | `prc_next_free_start` (IN OUT parameter) |
| How was the data cleaned? | `database/dml/06_clean.sql` and `CLEAN_LOG` (13 steps) |
| Why BULK COLLECT with LIMIT? | Memory stays bounded; `trace/` shows the TKPROF comparison |
| What did you change from Phase 0? | README, *Innovation* section |
