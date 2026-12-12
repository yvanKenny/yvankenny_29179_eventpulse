-- =====================================================================
-- Student : Yvan Kenny RUHUMURIZA   | Student ID : 29179
-- Group   : Tuesday (tue)           | Project    : EventPulse
-- Phase VI - SQL Trace of two transactions that do the SAME job
-- Run as  : yvan_admin (owner; uses the test clock so the rule allows DML)
-- =====================================================================
-- Job: cancel every undecided request (TENTATIVE / ON_HOLD /
-- WAITING_DECISION) whose event ended before 1 July 2013.
--   Transaction A (BULK)       pkg_ep_booking.expire_stale_requests:
--                              explicit cursor + BULK COLLECT LIMIT 1000 + FORALL
--   Transaction B (ROW BY ROW) a cursor FOR loop that calls
--                              prc_change_status once per reservation
-- Both are ROLLED BACK, so the data is unchanged; the audit rows written
-- by the triggers remain (autonomous transactions) - they are part of
-- what is measured.
-- Each transaction runs in a NEW session (CONNECT) with its own trace file
-- (TRACEFILE_IDENTIFIER). A fresh session matters: cursors opened in A
-- (trigger, audit) stay cached, and TKPROF could not name them in B's file.
-- Then format both with TKPROF (see trace/README.md).
-- =====================================================================

SET ECHO ON SERVEROUTPUT ON TIMING ON VERIFY OFF
@database/_check_pdb.sql
DEFINE db = //localhost:1521/tue_29179_yvan_eventpulse_db
ACCEPT owner_pw CHAR PROMPT 'YVAN_ADMIN password : ' HIDE
SPOOL screenshots/phase6_trace_run.txt


SELECT COUNT(*) AS rows_to_cancel FROM reservation
 WHERE status_code IN ('TENTATIVE','ON_HOLD','WAITING_DECISION') AND end_date < DATE '2013-07-01';

-- ======================= Transaction A: BULK (new session)
CONNECT yvan_admin/"&owner_pw"@&db
SET SERVEROUTPUT ON
-- a Saturday: changes allowed (no comment after EXEC: SQL*Plus would wrap it into the block)
EXEC pkg_ep_clock.set_test_date(DATE '2026-12-12')

ALTER SESSION SET STATISTICS_LEVEL = ALL;
ALTER SESSION SET TIMED_STATISTICS = TRUE;
ALTER SESSION SET TRACEFILE_IDENTIFIER = 'ep_A_bulk';
EXEC DBMS_SESSION.SESSION_TRACE_ENABLE(waits => TRUE, binds => FALSE)
DECLARE
  v_rows PLS_INTEGER;
BEGIN
  pkg_ep_booking.expire_stale_requests(DATE '2013-07-01', v_rows);
  DBMS_OUTPUT.PUT_LINE('A (bulk) cancelled ' || v_rows || ' rows');
END;
/
ROLLBACK;
EXEC DBMS_SESSION.SESSION_TRACE_DISABLE
SELECT value AS trace_file_A FROM v$diag_info WHERE name = 'Default Trace File';

-- ======================= Transaction B: ROW BY ROW (new session)
CONNECT yvan_admin/"&owner_pw"@&db
SET SERVEROUTPUT ON
-- a Saturday: changes allowed (no comment after EXEC: SQL*Plus would wrap it into the block)
EXEC pkg_ep_clock.set_test_date(DATE '2026-12-12')

ALTER SESSION SET STATISTICS_LEVEL = ALL;
ALTER SESSION SET TIMED_STATISTICS = TRUE;
ALTER SESSION SET TRACEFILE_IDENTIFIER = 'ep_B_rowbyrow';
EXEC DBMS_SESSION.SESSION_TRACE_ENABLE(waits => TRUE, binds => FALSE)
DECLARE
  v_old   reservation.status_code%TYPE;
  v_rows  PLS_INTEGER := 0;
BEGIN
  FOR r IN (SELECT reservation_id FROM reservation
             WHERE status_code IN ('TENTATIVE','ON_HOLD','WAITING_DECISION')
               AND end_date < DATE '2013-07-01') LOOP
    prc_change_status(r.reservation_id, 'CANCELLED', v_old);
    v_rows := v_rows + 1;
  END LOOP;
  DBMS_OUTPUT.PUT_LINE('B (row by row) cancelled ' || v_rows || ' rows');
END;
/
ROLLBACK;
EXEC DBMS_SESSION.SESSION_TRACE_DISABLE
SELECT value AS trace_file_B FROM v$diag_info WHERE name = 'Default Trace File';

EXEC pkg_ep_clock.clear_test_date

-- audit rows each transaction produced
SELECT TO_CHAR(action_time, 'HH24:MI') AS minute, result, COUNT(*) AS audit_rows, SUM(rows_affected) AS rows_changed
  FROM audit_log WHERE action_time > SYSTIMESTAMP - INTERVAL '15' MINUTE AND table_name = 'RESERVATION'
 GROUP BY TO_CHAR(action_time, 'HH24:MI'), result ORDER BY 1;
SPOOL OFF
UNDEFINE owner_pw

PROMPT Now run TKPROF on the two files printed above (see trace/README.md).
