# EventPulse innovation: booking desk, dashboard and audit monitor

**Student:** Yvan Kenny RUHUMURIZA · **ID:** 29179 · **Group:** Tuesday · **PDB:** `tue_29179_yvan_eventpulse_db`

## What it does

A small web app for the Chicago Park District booking desk, connected live to the EventPulse PDB. What each staff account sees:

| Page | Who sees it | What it reads or calls |
|---|---|---|
| Dashboard | everyone | KPIs, reservations per month with a year filter, busiest facilities, most requested permit types (views `vw_facility_monthly_usage`, `vw_event_type_summary`) |
| Public calendar | everyone | approved bookings by park and date (`vw_public_calendar`, WITH READ ONLY, no requestor codes) |
| Book facilities | clerk, manager | **calls `pkg_ep_booking.book_event`**: registers the event and reserves every chosen facility, all or nothing |
| Find a free date | clerk, manager | **calls `prc_next_free_start`** (IN OUT date) |
| Facility search | clerk, manager | **calls `prc_search_facilities`** (bind variables, whitelisted sort) |
| Approvals | manager | **calls `prc_change_status`** on Tentative / On Hold / Waiting Decision reservations |
| Audit monitor | manager | denied attempts per user per day, latest audit rows (`audit_log`, read only) |

The sidebar shows the PDB name, the connected user and whether changes are allowed today (`fn_restriction_reason`).

**Innovation option:** *User interface* (the app calls the PL/SQL procedures), with an *analytics dashboard* and a *security-monitoring* page on top.

**Why this option:** EventPulse solves double booking at the booking desk, and the people who suffer from it are desk clerks and organizers, not SQL Developer users. A desk app that calls the same procedures and triggers is what the system would really be used through.

**Phase 0 plan:** *(write the option and tool you named in your Phase 0 proposal. If it was different, say in one or two sentences why you changed it, as the brief requires.)*

## Tool and versions

| Component | Version | Why |
|---|---|---|
| Python | 3.12.10 (tested; 3.10+ works) | |
| Streamlit | 1.68.0 (tested; ≥ 1.36) | a web page from one Python file; charts and forms built in |
| python-oracledb | 26.2.0 (tested; ≥ 2.0), **thin mode** | connects straight to Oracle with no Oracle Client install |
| pandas | 3.1.2 (tested; ≥ 2.0) | tables for the charts |
| Playwright | 1.x, only for `take_screenshots.py` | drives the Microsoft Edge already on Windows to capture the evidence |
| Oracle Database | the course PDB (21c/23ai) | |

## How it stays secure, and why it cannot bypass the rules

- **Least privilege.** The app logs in as `EP_VIEWER01`, `EP_CLERK01` or `EP_MANAGER01` (Phase VI roles), never as `yvan_admin`. These users have **no INSERT, UPDATE or DELETE privilege on any table**. They can only run the granted procedures and read views.
- **Business rules stay in PL/SQL.** The app never writes SQL that changes data. Booking on a weekday or a holiday is refused by the Phase VI triggers with ORA-20100. The app shows the database's own message, and the attempt is in `AUDIT_LOG` with `db_user = EP_CLERK01` and `client_module = EventPulse Streamlit`. Double booking is refused by `fn_facility_is_free` and the compound trigger.
- **No SQL injection.** Every value typed in the app is a bind variable (`:park`, `:s`, `:names` …). The only text placed into SQL is the schema and object names, which are constants in the code.
- **No stored secrets.** The password is typed on the login form and kept only in the open session. Nothing is written to disk, and no password is in the repository.
- **The app can't open hidden pages.** It hides pages that a role cannot use, but that is only for convenience. Even if a viewer reached the booking page, Oracle would refuse the call (PLS-00201).

## Connect it to your PDB

1. The Phase IV–VI scripts must have been run. `plsql/triggers/11_security_roles_users.sql` creates the three staff users with passwords you choose.
2. Install Python 3.10+ from python.org (tick *Add python.exe to PATH*), then, from the repository folder:

   ```bash
   python -m venv .venv
   .venv\Scripts\activate            # Windows   (Linux/macOS: source .venv/bin/activate)
   pip install -r innovation/requirements.txt
   ```

3. If your database is not at `localhost:1521/tue_29179_yvan_eventpulse_db`, set it once:

   ```bash
   set EP_DSN=<host>:<port>/tue_29179_yvan_eventpulse_db      # Windows (Linux: export EP_DSN=...)
   ```

## Run it

```bash
streamlit run innovation/app.py
```

The browser opens at http://localhost:8501. Choose a staff account, type its password and press Connect.

## Live demo script (Task 6, step 5)

1. Log in as **EP_VIEWER01**: the dashboard and calendar work, and there are no booking pages.
2. Log in as **EP_CLERK01** → *Book facilities* → book 2 groves for next month.
   - On a weekday: *Refused by the database: INSERT on EVENT refused: Monday … is a weekday …*
   - On a weekend it saves, and a second booking of the same grove is refused as a double booking.
3. *Facility search*: type `x' OR '1'='1' --`. The result is 0 facilities, because the text is only data.
4. Log in as **EP_MANAGER01** → *Audit monitor*: the clerk's DENIED attempt is there with the user name, time, table and operation. Approve a tentative booking on *Approvals*.

## Screenshots

They are saved in `innovation/screenshots/`, and every page after the login shows the PDB name in the sidebar:
`01_login.png`, `02_dashboard.png`, `03_calendar.png`, `04_booking_refused_weekday.png`, `05_booking_saved_weekend.png`, `06_injection_attempt.png`, `07_audit_monitor.png`, `08_approvals.png`.

They are taken from the **live** app by a script:

1. With the database running, start the app in one terminal: `streamlit run innovation/app.py`.
2. In a second terminal (venv active), run:

   ```bash
   python innovation/take_screenshots.py      # asks for the 3 staff passwords (hidden)
   ```

The script logs in as each staff user, opens each page and saves the images.

- **On a weekday** you get `04_booking_refused_weekday.png`.
- **On a weekend** you get `05_booking_saved_weekend.png`, and a real TENTATIVE booking is saved.

Run it once on each kind of day to get both.
