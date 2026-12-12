-- =====================================================================
-- Student : Yvan Kenny RUHUMURIZA   | Student ID : 29179
-- Group   : Tuesday (tue)           | Project    : EventPulse
-- Phase V - Tests 02 : the four procedures (normal, edge, invalid,
--                      and "a failed call leaves no trace")
-- Output  : SPOOL screenshots/phase5_tests_02_procedures.txt
-- =====================================================================
-- Uses the real requestor REQ-00419, the real permit type
-- "Permit - Promotions" and facilities of park 21. Test bookings are
-- placed 400+ days ahead. Everything is rolled back at the end.
-- =====================================================================

SET ECHO OFF SERVEROUTPUT ON SIZE UNLIMITED LINESIZE 220
@database/_check_pdb.sql
SPOOL screenshots/phase5_tests_02_procedures.txt

DECLARE
  TYPE t_names IS TABLE OF facility.facility_name%TYPE;
  -- 8 facilities of park 21
  v_fac       t_names;
  v_base      DATE := TRUNC(SYSDATE) + 400;
  v_event1    event.event_id%TYPE;
  v_event2    event.event_id%TYPE;
  v_tmp_id    NUMBER;
  v_res1      reservation.reservation_id%TYPE;
  v_res2      reservation.reservation_id%TYPE;
  v_resA      reservation.reservation_id%TYPE;
  v_old       reservation.status_code%TYPE;
  v_date      DATE;
  v_count     PLS_INTEGER;
  v_actual    VARCHAR2(400);

  FUNCTION status_of (p_id NUMBER) RETURN VARCHAR2 IS
    v reservation.status_code%TYPE;
  BEGIN
    SELECT status_code INTO v FROM reservation WHERE reservation_id = p_id;
    RETURN v;
  END;
BEGIN
  SELECT facility_name BULK COLLECT INTO v_fac
    FROM (SELECT facility_name FROM facility WHERE park_id = 21 ORDER BY facility_name)
   WHERE ROWNUM <= 8;

  -- ================================================================== prc_register_event
  BEGIN
    prc_register_event('REQ-00419', 'EventPulse Test Org', 'Permit', 'Promotions', 'Phase V test event', 9999001, v_event1);
    SELECT COUNT(*) INTO v_count FROM organization WHERE organization_name = 'EventPulse Test Org';
    v_actual := CASE WHEN v_event1 IS NOT NULL AND v_count = 1 THEN 'event id returned, organization created' END;
  EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('P01', 'prc_register_event', 'NORMAL', 'REQ-00419, new org, Permit/Promotions',
                  'event id returned, organization created', v_actual);

  BEGIN
    prc_register_event('req-00419', NULL, 'permit', 'promotions', '  Phase V    spaced   name ', NULL, v_event2);
    SELECT event_name || ' / org=' || NVL(TO_CHAR(organization_id), 'NULL') INTO v_actual FROM event WHERE event_id = v_event2;
  EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('P02', 'prc_register_event', 'EDGE', 'no org, no order number, lower case, extra spaces',
                  'Phase V spaced name / org=NULL', v_actual);

  BEGIN
    SELECT COUNT(*) INTO v_count FROM organization;
    prc_register_event('REQ-00419', 'chicago run', 'Permit', 'Promotions', 'Phase V reuse org', NULL, v_tmp_id);
    SELECT CASE WHEN COUNT(*) = v_count THEN 'existing organization reused' ELSE 'new organization created' END
      INTO v_actual FROM organization;
  EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('P03', 'prc_register_event', 'EDGE', 'org ''chicago run'' in other case',
                  'existing organization reused', v_actual);

  BEGIN prc_register_event('REQ-00419', 'EventPulse Test Org', 'Permit', 'Promotions', 'Phase V test event', 9999001, v_tmp_id);
        v_actual := 'no error'; EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('P04', 'prc_register_event', 'INVALID', 'same event as P01 again', 'ORA-20007', v_actual);

  BEGIN prc_register_event('REQ-99998', NULL, 'Permit', 'Promotions', 'x', NULL, v_tmp_id);
        v_actual := 'no error'; EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('P05', 'prc_register_event', 'INVALID', 'unknown requestor REQ-99998', 'ORA-20006', v_actual);

  BEGIN prc_register_event('REQ-00419', NULL, 'Permit', 'Juggling', 'x', NULL, v_tmp_id);
        v_actual := 'no error'; EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('P06', 'prc_register_event', 'INVALID', 'unknown type Permit - Juggling', 'ORA-20006', v_actual);

  BEGIN prc_register_event('REQ-00419', NULL, 'Permit', 'Promotions', '   ', NULL, v_tmp_id);
        v_actual := 'no error'; EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('P07', 'prc_register_event', 'INVALID', 'blank event name', 'ORA-20008', v_actual);

  BEGIN prc_register_event('REQ-00419', NULL, 'Permit', 'Promotions', 'x', 0, v_tmp_id);
        v_actual := 'no error'; EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('P08', 'prc_register_event', 'INVALID', 'order number 0', 'ORA-20008', v_actual);

  -- the organization is inserted BEFORE the event insert fails (name longer than 200): it must be undone too
  BEGIN prc_register_event('REQ-00419', 'Org That Must Not Stay', 'Permit', 'Promotions', RPAD('Too long ', 250, 'x'), NULL, v_tmp_id);
  EXCEPTION WHEN OTHERS THEN NULL; END;
  SELECT CASE COUNT(*) WHEN 0 THEN 'new organization undone' ELSE 'organization left behind' END
    INTO v_actual FROM organization WHERE organization_name = 'Org That Must Not Stay';
  prc_test_record('P09', 'prc_register_event', 'TRANSACTION', 'new org + 250-char name (event insert fails after the org insert)',
                  'new organization undone', v_actual);

  -- ================================================================== prc_request_reservation
  BEGIN prc_request_reservation(v_event1, v_fac(1), v_base, v_base + 1, 'Y', v_res1); v_actual := status_of(v_res1);
  EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('R01', 'prc_request_reservation', 'NORMAL', 'fac1, base..base+1, exclusive', 'TENTATIVE', v_actual);

  BEGIN prc_request_reservation(v_event1, v_fac(2), TRUNC(SYSDATE), TRUNC(SYSDATE), 'Y', v_res2); v_actual := status_of(v_res2);
  EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('R02', 'prc_request_reservation', 'EDGE', 'start date = today (earliest allowed)', 'TENTATIVE', v_actual);

  BEGIN prc_request_reservation(v_event1, v_fac(3), v_base + 1000, v_base + 1000 + 366, 'Y', v_tmp_id); v_actual := status_of(v_tmp_id);
  EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('R03', 'prc_request_reservation', 'EDGE', 'end - start = 366 (longest allowed)', 'TENTATIVE', v_actual);

  BEGIN prc_request_reservation(v_event1, v_fac(4), v_base + 2000, v_base + 2000 + 367, 'Y', v_tmp_id); v_actual := 'no error';
  EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('R04', 'prc_request_reservation', 'INVALID', 'end - start = 367', 'ORA-20002', v_actual);

  BEGIN prc_request_reservation(v_event1, v_fac(4), TRUNC(SYSDATE) - 1, TRUNC(SYSDATE), 'Y', v_tmp_id); v_actual := 'no error';
  EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('R05', 'prc_request_reservation', 'INVALID', 'start yesterday', 'ORA-20002', v_actual);

  BEGIN prc_request_reservation(v_event1, v_fac(4), v_base + 5, v_base + 4, 'Y', v_tmp_id); v_actual := 'no error';
  EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('R06', 'prc_request_reservation', 'INVALID', 'end before start', 'ORA-20002', v_actual);

  BEGIN prc_request_reservation(v_event2, v_fac(1), v_base + 1, v_base + 1, 'Y', v_tmp_id); v_actual := 'no error';
  EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('R07', 'prc_request_reservation', 'INVALID', 'other event, overlaps R01 on fac1', 'ORA-20003', v_actual);

  BEGIN prc_request_reservation(v_event1, v_fac(5), v_base, v_base, 'N', v_tmp_id);
        prc_request_reservation(v_event2, v_fac(5), v_base, v_base, 'N', v_tmp_id); v_actual := status_of(v_tmp_id);
  EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('R08', 'prc_request_reservation', 'EDGE', 'two shared bookings on the same day', 'TENTATIVE', v_actual);

  BEGIN prc_request_reservation(v_event1, v_fac(5), v_base, v_base, 'N', v_tmp_id); v_actual := 'no error';
  EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('R09', 'prc_request_reservation', 'INVALID', 'same event + facility + start twice', 'ORA-20007', v_actual);

  BEGIN prc_request_reservation(v_event1, 'No Such Field', v_base, v_base, 'Y', v_tmp_id); v_actual := 'no error';
  EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('R10', 'prc_request_reservation', 'INVALID', 'unknown facility', 'ORA-20001', v_actual);

  BEGIN prc_request_reservation(0, v_fac(6), v_base, v_base, 'Y', v_tmp_id); v_actual := 'no error';
  EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('R11', 'prc_request_reservation', 'INVALID', 'event id 0', 'ORA-20006', v_actual);

  BEGIN prc_request_reservation(v_event1, v_fac(6), v_base, v_base, 'X', v_tmp_id); v_actual := 'no error';
  EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('R12', 'prc_request_reservation', 'INVALID', 'exclusive flag X', 'ORA-20008', v_actual);

  -- ================================================================== prc_change_status
  BEGIN prc_change_status(v_res1, 'APPROVED', v_old); v_actual := v_old || '->' || status_of(v_res1);
  EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('S01', 'prc_change_status', 'NORMAL', 'R01: TENTATIVE -> APPROVED', 'TENTATIVE->APPROVED', v_actual);

  BEGIN prc_change_status(v_res1, 'COMPLETED', v_old); v_actual := v_old || '->' || status_of(v_res1);
  EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('S02', 'prc_change_status', 'NORMAL', 'R01: APPROVED -> COMPLETED', 'APPROVED->COMPLETED', v_actual);

  BEGIN prc_change_status(v_res1, 'TENTATIVE', v_old); v_actual := 'no error';
  EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('S03', 'prc_change_status', 'INVALID', 'COMPLETED is final -> TENTATIVE', 'ORA-20005', v_actual);

  BEGIN prc_change_status(v_res2, 'MAYBE', v_old); v_actual := 'no error';
  EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('S04', 'prc_change_status', 'INVALID', 'unknown status MAYBE', 'ORA-20004', v_actual);

  BEGIN prc_change_status(0, 'APPROVED', v_old); v_actual := 'no error';
  EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('S05', 'prc_change_status', 'INVALID', 'reservation id 0', 'ORA-20006', v_actual);

  BEGIN prc_change_status(v_res2, '  cancelled ', v_old); v_actual := v_old || '->' || status_of(v_res2);
  EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('S06', 'prc_change_status', 'EDGE', 'R02 with '' cancelled '' (lower case, spaces)', 'TENTATIVE->CANCELLED', v_actual);

  -- A is denied (frees the facility), B takes the slot, A may not come back
  BEGIN
    prc_request_reservation(v_event1, v_fac(7), v_base + 50, v_base + 50, 'Y', v_resA);
    prc_change_status(v_resA, 'STAGE_DENIED', v_old);
    prc_request_reservation(v_event2, v_fac(7), v_base + 50, v_base + 50, 'Y', v_tmp_id);
    prc_change_status(v_resA, 'TENTATIVE', v_old);
    v_actual := 'no error';
  EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE || ' / A still ' || status_of(v_resA); END;
  prc_test_record('S07', 'prc_change_status', 'EDGE', 'STAGE_DENIED -> TENTATIVE after the slot was taken',
                  'ORA-20003 / A still STAGE_DENIED', v_actual);

  -- ================================================================== prc_next_free_start
  v_date := v_base + 200;
  BEGIN prc_next_free_start(v_fac(8), 2, v_date); v_actual := TO_CHAR(v_date - v_base);
  EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('N01', 'prc_next_free_start', 'NORMAL', 'empty facility, wanted base+200, 2 days', '200', v_actual);

  INSERT INTO reservation (event_id, facility_id, start_date, end_date, exclusive_use, status_code)
  VALUES (v_event1, fn_get_facility_id(v_fac(8)), v_base + 300, v_base + 302, 'Y', 'APPROVED');

  v_date := v_base + 300;
  BEGIN prc_next_free_start(v_fac(8), 1, v_date); v_actual := TO_CHAR(v_date - v_base);
  EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('N02', 'prc_next_free_start', 'NORMAL', 'booked base+300..302, wanted base+300', '303', v_actual);

  v_date := v_base + 297;
  BEGIN prc_next_free_start(v_fac(8), 3, v_date); v_actual := TO_CHAR(v_date - v_base);
  EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('N03', 'prc_next_free_start', 'EDGE', '3 days from base+297 end the day before the booking', '297', v_actual);

  v_date := v_base + 298;
  BEGIN prc_next_free_start(v_fac(8), 3, v_date); v_actual := TO_CHAR(v_date - v_base);
  EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('N04', 'prc_next_free_start', 'EDGE', '3 days from base+298 would overlap -> jump past it', '303', v_actual);

  -- block a whole year: nothing free inside the search window
  INSERT INTO reservation (event_id, facility_id, start_date, end_date, exclusive_use, status_code)
  VALUES (v_event1, fn_get_facility_id(v_fac(6)), v_base + 500, v_base + 866, 'Y', 'APPROVED');
  v_date := v_base + 500;
  BEGIN prc_next_free_start(v_fac(6), 1, v_date); v_actual := TO_CHAR(v_date - v_base);
  EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('N05', 'prc_next_free_start', 'EDGE', 'facility booked for the whole search window', 'ORA-20009', v_actual);
  prc_test_record('N06', 'prc_next_free_start', 'EDGE', 'IN OUT value after an error', '500', TO_CHAR(v_date - v_base));

  BEGIN v_date := v_base; prc_next_free_start(v_fac(8), 0, v_date); v_actual := 'no error';
  EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('N07', 'prc_next_free_start', 'INVALID', '0 days', 'ORA-20008', v_actual);

  BEGIN v_date := v_base; prc_next_free_start(v_fac(8), 368, v_date); v_actual := 'no error';
  EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('N08', 'prc_next_free_start', 'INVALID', '368 days', 'ORA-20008', v_actual);

  BEGIN v_date := NULL; prc_next_free_start(v_fac(8), 1, v_date); v_actual := 'no error';
  EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('N09', 'prc_next_free_start', 'INVALID', 'no start date', 'ORA-20002', v_actual);

  BEGIN v_date := v_base; prc_next_free_start('No Such Field', 1, v_date); v_actual := 'no error';
  EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('N10', 'prc_next_free_start', 'INVALID', 'unknown facility', 'ORA-20001', v_actual);

  -- leave the project data exactly as it was
  ROLLBACK;
END;
/
SPOOL OFF
