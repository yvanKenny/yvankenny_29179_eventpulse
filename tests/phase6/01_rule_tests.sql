-- =====================================================================
-- Student : Yvan Kenny RUHUMURIZA   | Student ID : 29179
-- Group   : Tuesday (tue)           | Project    : EventPulse
-- Phase VI - Tests 01 : weekday / weekend / holiday rule, audit log,
--                       compound trigger
-- Output  : SPOOL screenshots/phase6_tests_01_rule.txt
-- Run as  : yvan_admin (owner: only the owner may use the test clock)
-- =====================================================================
-- The rule depends on today's date. To test every case on any day, the
-- test sets pkg_ep_clock to a known day FOR THIS SESSION ONLY:
--   Mon 2026-12-14  ordinary weekday
--   Sat 2026-12-12  ordinary weekend day
--   Sat 2026-12-26  weekend AND public holiday (Boxing Day)
--   Fri 2027-01-01  weekday AND public holiday (New Year's Day)
-- Results go to TEST_LOG (created in Phase V, tests/phase5/00_test_log.sql).
-- All data changes are rolled back; audit rows stay (autonomous).
-- =====================================================================

SET ECHO OFF SERVEROUTPUT ON SIZE UNLIMITED LINESIZE 220
@database/_check_pdb.sql
SPOOL screenshots/phase6_tests_01_rule.txt

DECLARE
  c_monday     CONSTANT DATE := DATE '2026-12-14';
  c_saturday   CONSTANT DATE := DATE '2026-12-12';
  c_hol_sat    CONSTANT DATE := DATE '2026-12-26';
  c_hol_fri    CONSTANT DATE := DATE '2027-01-01';
  v_start_id   audit_log.audit_id%TYPE;
  v_attempts   PLS_INTEGER := 0;
  v_denied     PLS_INTEGER := 0;
  v_event      event.event_id%TYPE;
  v_fac        facility.facility_id%TYPE;
  v_fac2       facility.facility_id%TYPE;
  v_base       DATE := TRUNC(SYSDATE) + 400;
  v_res_id     reservation.reservation_id%TYPE;
  v_actual     VARCHAR2(400);
  v_msg        VARCHAR2(600);
  v_n          NUMBER;
  v_rows       PLS_INTEGER;

  -- count one attempt (and whether it should be denied) for the audit checks A04-A06
  PROCEDURE attempt (p_denied_expected BOOLEAN) IS
  BEGIN
    v_attempts := v_attempts + 1;
    IF p_denied_expected THEN v_denied := v_denied + 1; END IF;
  END;
BEGIN
  SELECT NVL(MAX(audit_id), 0) INTO v_start_id FROM audit_log;
  SELECT MIN(event_id) INTO v_event FROM event WHERE order_number = 26932;
  SELECT facility_id INTO v_fac FROM facility WHERE facility_name = 'Washington Picnic Grove 01';
  SELECT MIN(facility_id) INTO v_fac2 FROM facility WHERE park_id = 21 AND facility_id <> v_fac;

  -- ================================================================ the function
  prc_test_record('H01', 'fn_is_weekday_or_holiday', 'NORMAL', 'Mon 2026-12-14', 'Y', fn_is_weekday_or_holiday(c_monday));
  prc_test_record('H02', 'fn_is_weekday_or_holiday', 'NORMAL', 'Sat 2026-12-12', 'N', fn_is_weekday_or_holiday(c_saturday));
  prc_test_record('H03', 'fn_is_weekday_or_holiday', 'EDGE', 'Sat 2026-12-26 (Boxing Day)', 'Y', fn_is_weekday_or_holiday(c_hol_sat));
  prc_test_record('H04', 'fn_restriction_reason', 'EDGE', 'Fri 2027-01-01',
                  'Friday 2027-01-01 is a weekday and a public holiday (New Year''s Day).', fn_restriction_reason(c_hol_fri));
  prc_test_record('H05', 'pkg_ep_holiday.upcoming_holidays', 'EDGE', 'from 2026-12-31: window crosses the year end',
                  '2027-01-01 New Year''s Day; 2027-01-02 Day after New Year''s Day', pkg_ep_holiday.upcoming_holidays(DATE '2026-12-31'));
  prc_test_record('H06', 'pkg_ep_holiday.upcoming_holidays', 'EDGE', 'from 2027-01-31: window ends 2027-02-28',
                  '2027-02-01 National Heroes'' Day', pkg_ep_holiday.upcoming_holidays(DATE '2027-01-31'));
  prc_test_record('H07', 'pkg_ep_holiday.upcoming_holidays', 'EDGE', 'from 2026-12-27: Christmas already past',
                  '2027-01-01 New Year''s Day; 2027-01-02 Day after New Year''s Day', pkg_ep_holiday.upcoming_holidays(DATE '2026-12-27'));
  prc_test_record('H08', 'pkg_ep_holiday.upcoming_holidays', 'EDGE', 'from 2026-11-26: 2026-12-26 is exactly one month later, outside',
                  '2026-12-25 Christmas Day', pkg_ep_holiday.upcoming_holidays(DATE '2026-11-26'));

  -- ================================================================ weekday: everything denied
  pkg_ep_clock.set_test_date(c_monday);

  BEGIN attempt(TRUE); INSERT INTO organization (organization_name) VALUES ('Phase VI Weekday Org'); v_actual := 'done';
  EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; v_msg := SQLERRM; END;
  prc_test_record('W01', 'trg_organization_dml_rule', 'INVALID', 'INSERT on Monday', 'ORA-20100', v_actual);

  BEGIN attempt(TRUE); UPDATE organization SET organization_name = organization_name WHERE organization_name = 'Chicago Run'; v_actual := 'done';
  EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('W02', 'trg_organization_dml_rule', 'INVALID', 'UPDATE on Monday', 'ORA-20100', v_actual);

  BEGIN attempt(TRUE); DELETE FROM organization WHERE organization_name = 'Nobody'; v_actual := 'done';
  EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('W03', 'trg_organization_dml_rule', 'INVALID', 'DELETE on Monday (0 rows: still refused)', 'ORA-20100', v_actual);

  BEGIN attempt(TRUE);
        INSERT INTO reservation (event_id, facility_id, start_date, end_date) VALUES (v_event, v_fac, v_base, v_base); v_actual := 'done';
  EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('W04', 'trg_reservation_compound', 'INVALID', 'INSERT on Monday', 'ORA-20100', v_actual);

  BEGIN attempt(TRUE); UPDATE reservation SET exclusive_use = exclusive_use WHERE ROWNUM = 1; v_actual := 'done';
  EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('W05', 'trg_reservation_compound', 'INVALID', 'UPDATE on Monday', 'ORA-20100', v_actual);

  BEGIN attempt(TRUE); DELETE FROM reservation WHERE reservation_id = -1; v_actual := 'done';
  EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('W06', 'trg_reservation_compound', 'INVALID', 'DELETE on Monday', 'ORA-20100', v_actual);

  -- through a Phase V procedure: the same rule, same message
  BEGIN attempt(TRUE); prc_request_reservation(v_event, 'Washington Picnic Grove 01', v_base, v_base, 'Y', v_res_id); v_actual := 'done';
  EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('W07', 'prc_request_reservation + trigger', 'INVALID', 'booking procedure on Monday', 'ORA-20100', v_actual);

  -- the message the user sees
  DBMS_OUTPUT.PUT_LINE('Message shown to the user: ' || v_msg);
  prc_test_record('W08', 'prc_check_dml_window', 'INVALID', 'message of W01 is clear (what, why, when allowed)', 'clear',
                  CASE WHEN INSTR(v_msg, 'INSERT on ORGANIZATION refused') > 0 AND INSTR(v_msg, 'Monday 2026-12-14 is a weekday') > 0
                            AND INSTR(v_msg, 'Saturdays and Sundays') > 0 THEN 'clear' ELSE v_msg END);

  -- ================================================================ weekend: allowed
  pkg_ep_clock.set_test_date(c_saturday);

  BEGIN attempt(FALSE); INSERT INTO organization (organization_name) VALUES ('Phase VI Weekend Org'); v_actual := 'done';
  EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('W09', 'trg_organization_dml_rule', 'NORMAL', 'INSERT on Saturday', 'done', v_actual);

  BEGIN attempt(FALSE); UPDATE organization SET organization_name = 'Phase VI Weekend Org 2' WHERE organization_name = 'Phase VI Weekend Org'; v_actual := 'done';
  EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('W10', 'trg_organization_dml_rule', 'NORMAL', 'UPDATE on Saturday', 'done', v_actual);

  -- Two audit rows: ORGANIZATION DELETE, plus RESERVATION DELETE (0 rows). Oracle fires the
  -- statement triggers of tables linked by ON DELETE CASCADE (event -> reservation) even when
  -- no child row is touched, so the compound trigger checks and audits that statement too.
  attempt(FALSE);
  BEGIN attempt(FALSE); DELETE FROM organization WHERE organization_name = 'Phase VI Weekend Org 2'; v_actual := 'done';
  EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('W11', 'trg_organization_dml_rule', 'NORMAL', 'DELETE on Saturday', 'done', v_actual);

  BEGIN attempt(FALSE);
        INSERT INTO reservation (event_id, facility_id, start_date, end_date) VALUES (v_event, v_fac, v_base, v_base + 1)
        RETURNING reservation_id INTO v_res_id;
        v_actual := 'done';
  EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('W12', 'trg_reservation_compound', 'NORMAL', 'INSERT on Saturday', 'done', v_actual);

  SELECT rows_affected INTO v_n FROM audit_log
   WHERE audit_id = (SELECT MAX(audit_id) FROM audit_log WHERE table_name = 'RESERVATION');
  prc_test_record('A01', 'trg_reservation_compound', 'NORMAL', 'W12 audit row completed with rows_affected', '1', TO_CHAR(v_n));

  -- ================================================================ compound trigger: double booking
  BEGIN attempt(TRUE);
        INSERT INTO reservation (event_id, facility_id, start_date, end_date) VALUES (v_event, v_fac, v_base + 1, v_base + 1); v_actual := 'done';
  EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('C01', 'trg_reservation_compound', 'INVALID', 'plain INSERT overlapping W12 (bypasses the procedure)', 'ORA-20003', v_actual);

  -- two new rows that clash with EACH OTHER in one statement (row triggers could not see this: mutating table)
  BEGIN attempt(TRUE);
        INSERT INTO reservation (event_id, facility_id, start_date, end_date)
        SELECT v_event, v_fac2, v_base + 10, v_base + 10 FROM dual
        UNION ALL
        SELECT e.event_id, v_fac2, v_base + 10, v_base + 10 FROM event e WHERE e.event_id = (SELECT MAX(event_id) FROM event);
        v_actual := 'done';
  EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('C02', 'trg_reservation_compound', 'INVALID', 'one INSERT..SELECT with 2 clashing rows', 'ORA-20003', v_actual);

  SELECT result || ' / ' || rows_affected INTO v_actual FROM audit_log
   WHERE audit_id = (SELECT MAX(audit_id) FROM audit_log WHERE table_name = 'RESERVATION');
  prc_test_record('A02', 'trg_reservation_compound', 'NORMAL', 'C02 audit row: DENIED with 2 rows', 'DENIED / 2', v_actual);

  -- one UPDATE of many rows -> one audit row with the row count
  BEGIN attempt(FALSE);
        UPDATE reservation SET exclusive_use = exclusive_use WHERE start_date < DATE '2012-02-01';
        v_rows := SQL%ROWCOUNT; v_actual := 'done';
  EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  SELECT TO_CHAR(rows_affected) INTO v_actual FROM audit_log
   WHERE audit_id = (SELECT MAX(audit_id) FROM audit_log WHERE table_name = 'RESERVATION');
  prc_test_record('A03', 'trg_reservation_compound', 'EDGE', 'UPDATE of all January 2012 rows = 1 audit row', TO_CHAR(v_rows), v_actual);

  -- ================================================================ holidays: denied even on a weekend
  pkg_ep_clock.set_test_date(c_hol_sat);
  BEGIN attempt(TRUE); INSERT INTO organization (organization_name) VALUES ('Phase VI Holiday Org'); v_actual := 'done';
  EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; v_msg := SQLERRM; END;
  prc_test_record('W13', 'trg_organization_dml_rule', 'INVALID', 'INSERT on Saturday 2026-12-26 (Boxing Day)', 'ORA-20100', v_actual);
  DBMS_OUTPUT.PUT_LINE('Holiday message: ' || v_msg);

  pkg_ep_clock.set_test_date(c_hol_fri);
  BEGIN attempt(TRUE);
        INSERT INTO reservation (event_id, facility_id, start_date, end_date) VALUES (v_event, v_fac2, v_base + 20, v_base + 20); v_actual := 'done';
  EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('W14', 'trg_reservation_compound', 'INVALID', 'INSERT on Friday 2027-01-01 (New Year)', 'ORA-20100', v_actual);

  pkg_ep_clock.clear_test_date;
  -- undo the allowed test changes
  ROLLBACK;

  -- ================================================================ audit log completeness
  SELECT COUNT(*) INTO v_n FROM audit_log
   WHERE audit_id > v_start_id AND db_user = SYS_CONTEXT('USERENV','SESSION_USER') AND table_name <> 'TEST_LOG';
  prc_test_record('A04', 'audit_log', 'NORMAL', 'one audit row per attempt, with the user''s name',
                  TO_CHAR(v_attempts), TO_CHAR(v_n));
  SELECT COUNT(*) INTO v_n FROM audit_log WHERE audit_id > v_start_id AND result = 'DENIED';
  prc_test_record('A05', 'audit_log', 'NORMAL', 'denied attempts kept although each was rolled back',
                  TO_CHAR(v_denied), TO_CHAR(v_n));
  SELECT COUNT(*) INTO v_n FROM audit_log WHERE audit_id > v_start_id AND simulated = 'Y';
  prc_test_record('A06', 'audit_log', 'NORMAL', 'every test row is marked simulated = Y', TO_CHAR(v_attempts), TO_CHAR(v_n));

  -- audit log cannot be altered
  BEGIN DELETE FROM audit_log WHERE audit_id = v_start_id + 1; v_actual := 'done';
  EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('A07', 'trg_audit_log_append_only', 'INVALID', 'DELETE an audit row', 'ORA-20102', v_actual);
  BEGIN UPDATE audit_log SET db_user = 'SOMEONE_ELSE' WHERE audit_id = v_start_id + 1; v_actual := 'done';
  EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('A08', 'trg_audit_log_append_only', 'INVALID', 'change who made an attempt', 'ORA-20102', v_actual);

  -- the clock: real date again
  prc_test_record('K01', 'pkg_ep_clock', 'NORMAL', 'after clear_test_date', TO_CHAR(TRUNC(SYSDATE), 'YYYY-MM-DD'),
                  TO_CHAR(pkg_ep_clock.today, 'YYYY-MM-DD'));
  ROLLBACK;
END;
/

-- the audit rows written by this test (screenshot)
COLUMN db_user FORMAT A12
COLUMN table_name FORMAT A14
COLUMN reason FORMAT A70 WORD_WRAPPED
SELECT audit_id, db_user, TO_CHAR(action_time, 'YYYY-MM-DD HH24:MI:SS') AS action_time,
       TO_CHAR(checked_date, 'Dy YYYY-MM-DD', 'NLS_DATE_LANGUAGE=ENGLISH') AS checked_day, simulated,
       table_name, operation, result, rows_affected, reason
  FROM audit_log
 WHERE action_time > SYSTIMESTAMP - INTERVAL '10' MINUTE
 ORDER BY audit_id;
SPOOL OFF
