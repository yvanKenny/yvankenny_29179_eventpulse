-- =====================================================================
-- Student : Yvan Kenny RUHUMURIZA   | Student ID : 29179
-- Group   : Tuesday (tue)           | Project    : EventPulse
-- Phase IV - Script 08 : prove every constraint type rejects bad data
-- Run as  : yvan_admin in tue_29179_yvan_eventpulse_db (after 07)
-- Output  : SPOOL screenshots/phase4_08_constraint_tests.txt
-- =====================================================================
-- Each test PROMPTs the expected Oracle error, then runs a statement that
-- must FAIL. Nothing is committed: a ROLLBACK closes the script.
-- Run it before Phase VI switches on the weekday/holiday restriction.
-- =====================================================================

SET ECHO ON FEEDBACK ON LINESIZE 200
@database/_check_pdb.sql
SPOOL screenshots/phase4_08_constraint_tests.txt
WHENEVER SQLERROR CONTINUE

PROMPT === T1 PRIMARY KEY: park 21 already exists -> ORA-00001 (PK_PARK)
INSERT INTO park (park_id) VALUES (21);

PROMPT === T2 PRIMARY KEY on identity: a surrogate key cannot be typed in -> ORA-32795
INSERT INTO facility (facility_id, facility_name) VALUES (1, 'Test field');

PROMPT === T3 FOREIGN KEY: event 99999999 does not exist -> ORA-02291 (FK_RESERVATION_EVENT)
INSERT INTO reservation (event_id, facility_id, start_date, end_date)
VALUES (99999999, (SELECT facility_id FROM facility WHERE facility_name = 'Washington Picnic Grove 01'),
        DATE '2026-06-06', DATE '2026-06-06');

PROMPT === T4 FOREIGN KEY: unknown status code -> ORA-02291 (FK_RESERVATION_PERMIT_STATUS)
UPDATE reservation SET status_code = 'MAYBE'
 WHERE event_id = (SELECT event_id FROM event WHERE order_number = 26932 AND ROWNUM = 1);

PROMPT === T5 NOT NULL: a facility needs a name -> ORA-01400 (NN_FACILITY_NAME)
INSERT INTO facility (facility_name, park_id) VALUES (NULL, 21);

PROMPT === T6 NOT NULL: an event needs a requestor -> ORA-01400 (NN_EVENT_REQUESTOR_ID)
INSERT INTO event (requestor_id, event_type_id, event_name)
VALUES (NULL, (SELECT MIN(event_type_id) FROM event_type), 'No applicant');

PROMPT === T7 UNIQUE: facility name already used -> ORA-00001 (UQ_FACILITY_NAME)
INSERT INTO facility (facility_name, park_id) VALUES ('Washington Picnic Grove 01', 21);

PROMPT === T8 UNIQUE (composite): same event, facility and start day twice -> ORA-00001 (UQ_RESERVATION_EVENT_FAC_START)
INSERT INTO reservation (event_id, facility_id, start_date, end_date)
SELECT event_id, facility_id, start_date, end_date FROM reservation WHERE ROWNUM = 1;

PROMPT === T9 CHECK: end date before start date -> ORA-02290 (CK_RESERVATION_DATES)
UPDATE reservation SET end_date = start_date - 1
 WHERE event_id = (SELECT event_id FROM event WHERE order_number = 26932 AND ROWNUM = 1);

PROMPT === T10 CHECK: a real requestor must be anonymised (REQ-nnnnn), never a name -> ORA-02290 (CK_REQUESTOR_CODE)
INSERT INTO requestor (requestor_code, is_system_account) VALUES ('John Smith', 'N');

PROMPT === T11 CHECK: exclusive_use only Y or N -> ORA-02290 (CK_RESERVATION_EXCLUSIVE)
UPDATE reservation SET exclusive_use = 'X' WHERE ROWNUM = 1;

PROMPT === T12 CHECK: reservations are whole days -> ORA-02290 (CK_RESERVATION_START_DAY)
UPDATE reservation SET start_date = start_date + 0.5, end_date = end_date + 1 WHERE ROWNUM = 1;

PROMPT === T13 CHECK OPTION view: the 2020 desk cannot move a booking to 2019 -> ORA-01402
UPDATE vw_season_2020_desk SET start_date = DATE '2019-12-31', end_date = DATE '2019-12-31' WHERE ROWNUM = 1;

PROMPT === T14 READ ONLY view: the public calendar cannot be changed -> ORA-42399
DELETE FROM vw_public_calendar WHERE ROWNUM = 1;

PROMPT === T15 DEFAULT (must SUCCEED): status, exclusive_use and recorded_on filled in automatically
INSERT INTO reservation (event_id, facility_id, start_date, end_date)
VALUES ((SELECT event_id FROM event WHERE order_number = 26932 AND ROWNUM = 1),
        (SELECT facility_id FROM facility WHERE facility_name = 'Washington Picnic Grove 03'),
        DATE '2026-06-06', DATE '2026-06-06');
SELECT reservation_id, status_code, exclusive_use, recorded_on
  FROM reservation WHERE start_date = DATE '2026-06-06';

ROLLBACK;
PROMPT === All test changes rolled back.

-- Status of every constraint (all must be ENABLED / VALIDATED; no SYS_C names)
COLUMN table_name FORMAT A16
COLUMN constraint_name FORMAT A32
SELECT table_name, constraint_name, constraint_type AS type, status, validated, delete_rule
  FROM user_constraints
 WHERE table_name IN ('EVENT_CATEGORY','EVENT_TYPE','PARK','FACILITY','ORGANIZATION',
                      'REQUESTOR','PERMIT_STATUS','EVENT','RESERVATION')
 ORDER BY table_name, constraint_type, constraint_name;

SELECT COUNT(*) AS constraints_total,
       SUM(CASE WHEN status = 'ENABLED' AND validated = 'VALIDATED' THEN 1 ELSE 0 END) AS enabled_validated,
       SUM(CASE WHEN constraint_name LIKE 'SYS\_C%' ESCAPE '\' THEN 1 ELSE 0 END) AS system_named
  FROM user_constraints
 WHERE table_name IN ('EVENT_CATEGORY','EVENT_TYPE','PARK','FACILITY','ORGANIZATION',
                      'REQUESTOR','PERMIT_STATUS','EVENT','RESERVATION');
SPOOL OFF
