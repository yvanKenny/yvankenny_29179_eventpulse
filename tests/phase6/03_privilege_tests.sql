-- =====================================================================
-- Student : Yvan Kenny RUHUMURIZA   | Student ID : 29179
-- Group   : Tuesday (tue)           | Project    : EventPulse
-- Phase VI - Tests 03 : users without the required privileges are blocked
-- Output  : SPOOL screenshots/phase6_tests_03_privileges.txt
-- Run in SQL*Plus from the repository folder (it CONNECTs as each user).
-- Passwords are asked for and never stored.
-- Each statement marked "EXPECT ORA-..." must fail with that error.
-- =====================================================================

SET ECHO ON FEEDBACK ON LINESIZE 200 SERVEROUTPUT ON VERIFY OFF
DEFINE db = //localhost:1521/tue_29179_yvan_eventpulse_db
ACCEPT viewer_pw  CHAR PROMPT 'EP_VIEWER01 password  : ' HIDE
ACCEPT clerk_pw   CHAR PROMPT 'EP_CLERK01 password   : ' HIDE
ACCEPT manager_pw CHAR PROMPT 'EP_MANAGER01 password : ' HIDE
ACCEPT owner_pw   CHAR PROMPT 'YVAN_ADMIN password   : ' HIDE
SPOOL screenshots/phase6_tests_03_privileges.txt
WHENEVER SQLERROR CONTINUE

PROMPT ======================= VIEWER: may only read the public views
CONNECT ep_viewer01/"&viewer_pw"@&db
SELECT SYS_CONTEXT('USERENV','CON_NAME') AS pdb, USER AS connected_as FROM dual;
-- allowed
SELECT COUNT(*) AS public_calendar_rows FROM yvan_admin.vw_public_calendar;
PROMPT EXPECT ORA-00942 (no privilege: the table is invisible to this user)
SELECT COUNT(*) FROM yvan_admin.reservation;
PROMPT EXPECT ORA-00942
INSERT INTO yvan_admin.reservation (event_id, facility_id, start_date, end_date) VALUES (1, 1, SYSDATE, SYSDATE);
PROMPT EXPECT PLS-00201 (no EXECUTE on the booking procedure)
DECLARE v NUMBER; BEGIN yvan_admin.prc_request_reservation(1, 'Washington Picnic Grove 01', SYSDATE + 400, SYSDATE + 400, 'Y', v); END;
/
PROMPT EXPECT ORA-41900 (26ai; ORA-01031 on older versions) or ORA-42399 (the calendar view is WITH READ ONLY and not granted for DML)
DELETE FROM yvan_admin.vw_public_calendar WHERE ROWNUM = 1;

PROMPT ======================= CLERK: books through procedures only
CONNECT ep_clerk01/"&clerk_pw"@&db
SELECT SYS_CONTEXT('USERENV','CON_NAME') AS pdb, USER AS connected_as FROM dual;
-- allowed
SELECT COUNT(*) AS reservation_detail_rows FROM yvan_admin.vw_reservation_details;
PROMPT EXPECT ORA-00942 (no UPDATE on the table: changes must go through the procedures)
UPDATE yvan_admin.reservation SET status_code = 'APPROVED' WHERE ROWNUM = 1;
PROMPT EXPECT PLS-00201 (approving is a manager task)
DECLARE v VARCHAR2(20); BEGIN yvan_admin.prc_change_status(1, 'APPROVED', v); END;
/
PROMPT EXPECT PLS-00201 (the test clock is not granted: employees cannot fake the date)
EXEC yvan_admin.pkg_ep_clock.set_test_date(DATE '2026-12-12')
PROMPT EXPECT ORA-00942 (no access to the audit log)
SELECT COUNT(*) FROM yvan_admin.audit_log;
PROMPT Booking through the allowed procedure: on a weekday/holiday EXPECT ORA-20100, on a weekend it succeeds
DECLARE
  v_event NUMBER;
  v_res   NUMBER;
BEGIN
  yvan_admin.prc_register_event('REQ-00419', NULL, 'Permit', 'Promotions', 'Clerk privilege test', NULL, v_event);
  yvan_admin.prc_request_reservation(v_event, 'Washington Picnic Grove 01', TRUNC(SYSDATE) + 400, TRUNC(SYSDATE) + 400, 'Y', v_res);
  DBMS_OUTPUT.PUT_LINE('Booked reservation ' || v_res || ' (weekend). Rolling back.');
  ROLLBACK;
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('Refused: ' || SQLERRM);
END;
/
PROMPT Safe search is allowed
VARIABLE rc REFCURSOR
EXEC yvan_admin.prc_search_facilities('washington picnic', 21, 'NAME', :rc)
PRINT rc

PROMPT ======================= MANAGER: reads the audit log, cannot change it
CONNECT ep_manager01/"&manager_pw"@&db
SELECT SYS_CONTEXT('USERENV','CON_NAME') AS pdb, USER AS connected_as FROM dual;
COLUMN db_user FORMAT A12
COLUMN reason FORMAT A60 WORD_WRAPPED
-- the clerk's attempts, by name
SELECT audit_id, db_user, TO_CHAR(action_time, 'YYYY-MM-DD HH24:MI:SS') AS action_time, table_name, operation, result, reason
  FROM yvan_admin.audit_log
 WHERE db_user = 'EP_CLERK01' ORDER BY audit_id;
PROMPT EXPECT ORA-41900 on 26ai, ORA-01031 on older versions (SELECT only)
DELETE FROM yvan_admin.audit_log WHERE db_user = 'EP_CLERK01';
PROMPT EXPECT ORA-41900 on 26ai, ORA-01031 on older versions
UPDATE yvan_admin.audit_log SET result = 'ALLOWED' WHERE result = 'DENIED';

PROMPT ======================= back to the owner
CONNECT yvan_admin/"&owner_pw"@&db
SELECT SYS_CONTEXT('USERENV','CON_NAME') AS pdb, USER AS connected_as FROM dual;
UNDEFINE viewer_pw clerk_pw manager_pw owner_pw
SPOOL OFF
