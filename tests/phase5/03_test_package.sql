-- =====================================================================
-- Student : Yvan Kenny RUHUMURIZA   | Student ID : 29179
-- Group   : Tuesday (tue)           | Project    : EventPulse
-- Phase V - Tests 03 : PKG_EP_BOOKING (public calls, bulk job, and the
--                      proof that private subprograms are hidden)
-- Output  : SPOOL screenshots/phase5_tests_03_package.txt
-- =====================================================================

SET ECHO OFF SERVEROUTPUT ON SIZE UNLIMITED LINESIZE 220
@database/_check_pdb.sql
SPOOL screenshots/phase5_tests_03_package.txt

DECLARE
  v_base       DATE := TRUNC(SYSDATE) + 400;
  -- first 5 facilities of park 21
  v_all        pkg_ep_booking.t_facility_names;
  v_list       pkg_ep_booking.t_facility_names;
  v_event_id   event.event_id%TYPE;
  v_made       PLS_INTEGER;
  v_rows       PLS_INTEGER;
  v_expected   VARCHAR2(400);
  v_actual     VARCHAR2(400);
  v_ev_before  PLS_INTEGER;
  v_rs_before  PLS_INTEGER;
  v_ev_after   PLS_INTEGER;
  v_rs_after   PLS_INTEGER;
BEGIN
  SELECT facility_name BULK COLLECT INTO v_all
    FROM (SELECT facility_name FROM facility WHERE park_id = 21 ORDER BY facility_name)
   WHERE ROWNUM <= 5;
  v_list := pkg_ep_booking.t_facility_names(v_all(1), v_all(2), v_all(3));

  -- ================================================================ book_event
  BEGIN
    pkg_ep_booking.book_event('REQ-00419', 'Chicago Run', 'Permit', 'Promotions', 'Phase V package event', 9999101,
                              v_list, v_base, v_base + 1, 'Y', v_event_id, v_made);
    v_actual := v_made || ' reservations';
  EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('K01', 'pkg_ep_booking.book_event', 'NORMAL', '3 facilities of park 21, 2 days', '3 reservations', v_actual);

  BEGIN
    pkg_ep_booking.book_event('REQ-00419', NULL, 'Permit', 'Promotions', 'Phase V empty list', NULL,
                              pkg_ep_booking.t_facility_names(), v_base, v_base, 'Y', v_event_id, v_made);
    v_actual := 'no error';
  EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('K02', 'pkg_ep_booking.book_event', 'INVALID', 'empty facility list', 'ORA-20008', v_actual);

  BEGIN
    pkg_ep_booking.book_event('REQ-00419', NULL, 'Permit', 'Promotions', 'Phase V reversed', NULL,
                              v_list, v_base + 9, v_base + 8, 'Y', v_event_id, v_made);
    v_actual := 'no error';
  EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('K03', 'pkg_ep_booking.book_event', 'INVALID', 'end before start', 'ORA-20002', v_actual);

  -- all-or-nothing: facilities 4 and 5 are free, facility 1 was taken by K01
  SELECT COUNT(*) INTO v_ev_before FROM event;
  SELECT COUNT(*) INTO v_rs_before FROM reservation;
  BEGIN
    pkg_ep_booking.book_event('REQ-00419', 'Brand New Org K04', 'Permit', 'Promotions', 'Phase V half booking', NULL,
      pkg_ep_booking.t_facility_names(v_all(4), v_all(5), v_all(1)),
      v_base, v_base, 'Y', v_event_id, v_made);
    v_actual := 'no error';
  EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  SELECT COUNT(*) INTO v_ev_after FROM event;
  SELECT COUNT(*) INTO v_rs_after FROM reservation;
  v_actual := v_actual || CASE WHEN v_ev_after = v_ev_before AND v_rs_after = v_rs_before
                               THEN ' / nothing saved' ELSE ' / PARTIAL DATA LEFT' END;
  prc_test_record('K04', 'pkg_ep_booking.book_event', 'TRANSACTION',
                  '3 facilities, the 3rd is busy (2 reservations made before the failure)', 'ORA-20003 / nothing saved', v_actual);

  -- ================================================================ expire_stale_requests
  SELECT TO_CHAR(COUNT(*)) INTO v_expected FROM reservation
   WHERE status_code IN ('TENTATIVE','ON_HOLD','WAITING_DECISION') AND end_date < DATE '2016-01-01';
  BEGIN pkg_ep_booking.expire_stale_requests(DATE '2016-01-01', v_rows); v_actual := TO_CHAR(v_rows);
  EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('K05', 'pkg_ep_booking.expire_stale_requests', 'NORMAL', 'cut-off 2016-01-01 (count before = expected)', v_expected, v_actual);

  SELECT TO_CHAR(COUNT(*)) INTO v_actual FROM reservation
   WHERE status_code IN ('TENTATIVE','ON_HOLD','WAITING_DECISION') AND end_date < DATE '2016-01-01';
  prc_test_record('K06', 'pkg_ep_booking.expire_stale_requests', 'NORMAL', 'undecided requests left before 2016', '0', v_actual);

  BEGIN pkg_ep_booking.expire_stale_requests(DATE '2016-01-01', v_rows); v_actual := TO_CHAR(v_rows);
  EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('K07', 'pkg_ep_booking.expire_stale_requests', 'EDGE', 'run twice: second run finds nothing', '0', v_actual);

  BEGIN pkg_ep_booking.expire_stale_requests(DATE '2012-01-01', v_rows); v_actual := TO_CHAR(v_rows);
  EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('K08', 'pkg_ep_booking.expire_stale_requests', 'EDGE', 'cut-off = first day of the data', '0', v_actual);

  BEGIN pkg_ep_booking.expire_stale_requests(TRUNC(SYSDATE) + 1, v_rows); v_actual := 'no error';
  EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('K09', 'pkg_ep_booking.expire_stale_requests', 'INVALID', 'cut-off tomorrow', 'ORA-20002', v_actual);

  BEGIN pkg_ep_booking.expire_stale_requests(NULL, v_rows); v_actual := 'no error';
  EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('K10', 'pkg_ep_booking.expire_stale_requests', 'INVALID', 'no cut-off date', 'ORA-20002', v_actual);

  -- ================================================================ print_facility_calendar
  BEGIN pkg_ep_booking.print_facility_calendar('Washington Picnic Grove 01', DATE '2019-06-01', DATE '2019-06-30'); v_actual := 'printed';
  EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('K11', 'pkg_ep_booking.print_facility_calendar', 'NORMAL', 'Washington Picnic Grove 01, June 2019', 'printed', v_actual);

  BEGIN pkg_ep_booking.print_facility_calendar('Washington Picnic Grove 01', v_base + 3000, v_base + 3000); v_actual := 'printed';
  EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('K12', 'pkg_ep_booking.print_facility_calendar', 'EDGE', 'one-day period with no bookings', 'printed', v_actual);

  BEGIN pkg_ep_booking.print_facility_calendar('Washington Picnic Grove 01', DATE '2019-06-30', DATE '2019-06-01'); v_actual := 'printed';
  EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('K13', 'pkg_ep_booking.print_facility_calendar', 'INVALID', 'period reversed', 'ORA-20002', v_actual);

  BEGIN pkg_ep_booking.print_facility_calendar('No Such Field', DATE '2019-06-01', DATE '2019-06-30'); v_actual := 'printed';
  EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('K14', 'pkg_ep_booking.print_facility_calendar', 'INVALID', 'unknown facility', 'ORA-20001', v_actual);

  -- ================================================================ private subprograms are hidden
  BEGIN
    EXECUTE IMMEDIATE 'BEGIN pkg_ep_booking.assert_period(SYSDATE, SYSDATE); END;';
    v_actual := 'callable';
  EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('K15', 'pkg_ep_booking (private)', 'INVALID', 'call private assert_period from outside',
                  -- PLS-00302: component must be declared
                  'ORA-6550', v_actual);

  ROLLBACK;
END;
/
SPOOL OFF
