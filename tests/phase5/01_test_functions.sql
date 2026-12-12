-- =====================================================================
-- Student : Yvan Kenny RUHUMURIZA   | Student ID : 29179
-- Group   : Tuesday (tue)           | Project    : EventPulse
-- Phase V - Tests 01 : the four functions (normal, edge, invalid)
-- Output  : SPOOL screenshots/phase5_tests_01_functions.txt
-- =====================================================================
-- Test bookings are placed 400+ days in the future, where the real data
-- (2012-2020) has nothing, so the expected answers are known exactly.
-- Everything is rolled back at the end; only TEST_LOG keeps the results.
-- Run before the Phase VI weekday/holiday trigger is enabled, or on a
-- weekend/holiday (it blocks the test inserts on weekdays).
-- =====================================================================

SET ECHO OFF SERVEROUTPUT ON SIZE UNLIMITED LINESIZE 220
@database/_check_pdb.sql
SPOOL screenshots/phase5_tests_01_functions.txt

DECLARE
  -- empty future period
  v_base      DATE := TRUNC(SYSDATE) + 400;
  -- Washington Picnic Grove 01
  v_fac1      facility.facility_id%TYPE;
  -- another facility of park 21
  v_fac2      facility.facility_id%TYPE;
  -- event of permit #26932
  v_event     event.event_id%TYPE;
  v_res_id    reservation.reservation_id%TYPE;
  v_expected  VARCHAR2(400);
  v_actual    VARCHAR2(400);
BEGIN
  SELECT facility_id INTO v_fac1 FROM facility WHERE facility_name = 'Washington Picnic Grove 01';
  SELECT MIN(facility_id) INTO v_fac2 FROM facility WHERE park_id = 21 AND facility_id <> v_fac1;
  SELECT MIN(event_id) INTO v_event FROM event WHERE order_number = 26932;

  -- fixtures: an exclusive APPROVED booking on fac1 for days base..base+2,
  --           a shared APPROVED booking on fac2 for day base
  INSERT INTO reservation (event_id, facility_id, start_date, end_date, exclusive_use, status_code)
  VALUES (v_event, v_fac1, v_base, v_base + 2, 'Y', 'APPROVED') RETURNING reservation_id INTO v_res_id;
  INSERT INTO reservation (event_id, facility_id, start_date, end_date, exclusive_use, status_code)
  VALUES (v_event, v_fac2, v_base, v_base, 'N', 'APPROVED');

  ------------------------------------------------------------------ fn_get_facility_id
  BEGIN v_actual := fn_get_facility_id('Washington Picnic Grove 01'); EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('F01', 'fn_get_facility_id', 'NORMAL', '''Washington Picnic Grove 01''', TO_CHAR(v_fac1), v_actual);

  BEGIN v_actual := fn_get_facility_id('  washington PICNIC grove 01 '); EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('F02', 'fn_get_facility_id', 'EDGE', 'mixed case + spaces', TO_CHAR(v_fac1), v_actual);

  BEGIN v_actual := fn_get_facility_id('No Such Field'); EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('F03', 'fn_get_facility_id', 'INVALID', '''No Such Field''', 'ORA-20001', v_actual);

  BEGIN v_actual := fn_get_facility_id(NULL); EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('F04', 'fn_get_facility_id', 'INVALID', 'NULL', 'ORA-20008', v_actual);

  ------------------------------------------------------------------ fn_facility_is_free
  BEGIN v_actual := fn_facility_is_free(v_fac1, v_base + 10, v_base + 12); EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('F05', 'fn_facility_is_free', 'NORMAL', 'fac1, empty dates base+10..12', 'Y', v_actual);

  BEGIN v_actual := fn_facility_is_free(v_fac1, v_base + 1, v_base + 1); EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('F06', 'fn_facility_is_free', 'NORMAL', 'fac1, base+1 inside an exclusive booking', 'N', v_actual);

  BEGIN v_actual := fn_facility_is_free(v_fac1, v_base + 2, v_base + 5); EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('F07', 'fn_facility_is_free', 'EDGE', 'starts on the last booked day (base+2)', 'N', v_actual);

  BEGIN v_actual := fn_facility_is_free(v_fac1, v_base + 3, v_base + 5); EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('F08', 'fn_facility_is_free', 'EDGE', 'starts the day after the booking ends (base+3)', 'Y', v_actual);

  BEGIN v_actual := fn_facility_is_free(v_fac2, v_base, v_base, 'N'); EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('F09', 'fn_facility_is_free', 'EDGE', 'shared request over a shared booking', 'Y', v_actual);

  BEGIN v_actual := fn_facility_is_free(v_fac2, v_base, v_base, 'Y'); EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('F10', 'fn_facility_is_free', 'EDGE', 'exclusive request over a shared booking', 'N', v_actual);

  BEGIN v_actual := fn_facility_is_free(v_fac1, v_base, v_base + 2, 'Y', v_res_id); EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('F11', 'fn_facility_is_free', 'EDGE', 'booking checks itself (ignore own id)', 'Y', v_actual);

  BEGIN v_actual := fn_facility_is_free(v_fac1, v_base + 5, v_base + 4); EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('F12', 'fn_facility_is_free', 'INVALID', 'end before start', 'ORA-20002', v_actual);

  BEGIN v_actual := fn_facility_is_free(-1, v_base, v_base); EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('F13', 'fn_facility_is_free', 'INVALID', 'facility id -1', 'ORA-20001', v_actual);

  ------------------------------------------------------------------ fn_booked_days
  BEGIN v_actual := fn_booked_days(v_fac1, v_base, v_base + 9); EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('F14', 'fn_booked_days', 'NORMAL', 'fac1, period base..base+9 (3-day booking)', '3', v_actual);

  BEGIN v_actual := fn_booked_days(v_fac1, v_base + 1, v_base + 1); EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('F15', 'fn_booked_days', 'EDGE', 'one-day period cuts the booking', '1', v_actual);

  BEGIN v_actual := fn_booked_days(v_fac1, v_base + 3, v_base + 30); EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('F16', 'fn_booked_days', 'EDGE', 'period with no bookings', '0', v_actual);

  -- real data: independent count for June 2019, computed day by day
  SELECT TO_CHAR(COUNT(*)) INTO v_expected
    FROM reservation r
    JOIN permit_status s ON s.status_code = r.status_code AND s.occupies_facility = 'Y'
    JOIN (SELECT DATE '2019-06-01' + LEVEL - 1 AS d FROM dual CONNECT BY LEVEL <= 30) days
      ON days.d BETWEEN r.start_date AND r.end_date
   WHERE r.facility_id = v_fac1;
  BEGIN v_actual := fn_booked_days(v_fac1, DATE '2019-06-01', DATE '2019-06-30'); EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('F17', 'fn_booked_days', 'NORMAL', 'real data, fac1, June 2019 (day-by-day count)', v_expected, v_actual);

  BEGIN v_actual := fn_booked_days(v_fac1, v_base + 9, v_base); EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('F18', 'fn_booked_days', 'INVALID', 'period reversed', 'ORA-20002', v_actual);

  ------------------------------------------------------------------ fn_requestor_approval_rate
  -- remove the fixtures so the rate uses real data only
  ROLLBACK;

  SELECT TO_CHAR(ROUND(100 * SUM(CASE WHEN r.status_code IN ('APPROVED','COMPLETED') THEN 1 ELSE 0 END) / COUNT(*), 1))
    INTO v_expected
    FROM reservation r JOIN event e ON e.event_id = r.event_id
    JOIN requestor q ON q.requestor_id = e.requestor_id
   WHERE q.requestor_code = 'REQ-00419';
  BEGIN v_actual := fn_requestor_approval_rate('REQ-00419'); EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('F19', 'fn_requestor_approval_rate', 'NORMAL', '''REQ-00419''', v_expected, v_actual);

  BEGIN v_actual := fn_requestor_approval_rate(' req-00419 '); EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('F20', 'fn_requestor_approval_rate', 'EDGE', 'lower case + spaces', v_expected, v_actual);

  -- new applicant, no history
  INSERT INTO requestor (requestor_code) VALUES ('REQ-99999');
  BEGIN v_actual := fn_requestor_approval_rate('REQ-99999'); EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('F21', 'fn_requestor_approval_rate', 'EDGE', 'requestor with no reservations', NULL, v_actual);

  BEGIN v_actual := fn_requestor_approval_rate('REQ-00000'); EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('F22', 'fn_requestor_approval_rate', 'INVALID', '''REQ-00000'' (not registered)', 'ORA-20006', v_actual);

  BEGIN v_actual := fn_requestor_approval_rate(NULL); EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('F23', 'fn_requestor_approval_rate', 'INVALID', 'NULL', 'ORA-20008', v_actual);

  ROLLBACK;
END;
/

-- the functions also work inside plain SQL
SELECT facility_name,
       fn_facility_is_free(facility_id, DATE '2019-06-01', DATE '2019-06-01') AS free_on_2019_06_01,
       fn_booked_days(facility_id, DATE '2019-06-01', DATE '2019-06-30')      AS booked_days_june_2019
  FROM facility WHERE facility_name LIKE 'Washington Picnic Grove 0%' ORDER BY facility_name;
SPOOL OFF
