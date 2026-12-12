-- =====================================================================
-- Student : Yvan Kenny RUHUMURIZA   | Student ID : 29179
-- Group   : Tuesday (tue)           | Project    : EventPulse
-- Phase V - Tests 04 : COMMIT, ROLLBACK and SAVEPOINT, step by step
-- Output  : SPOOL screenshots/phase5_tests_04_transactions.txt
-- =====================================================================
-- T1  SAVEPOINT / ROLLBACK TO: undo only the second of two steps
-- T2  a failure part-way through book_event leaves the data unchanged
--     (counts printed before and after, for the screenshot)
-- T3  COMMIT makes a booking permanent; it is then removed and the
--     removal committed, so the data ends as it started
-- =====================================================================

SET ECHO ON SERVEROUTPUT ON SIZE UNLIMITED LINESIZE 220
@database/_check_pdb.sql
SPOOL screenshots/phase5_tests_04_transactions.txt

PROMPT ===== Starting point
SELECT (SELECT COUNT(*) FROM event) AS events, (SELECT COUNT(*) FROM reservation) AS reservations,
       (SELECT COUNT(*) FROM organization) AS organizations FROM dual;

PROMPT ===== T1 SAVEPOINT: keep step 1, undo step 2
DECLARE
  v_a  event.event_id%TYPE;
  v_b  event.event_id%TYPE;
  v_n  PLS_INTEGER;
BEGIN
  prc_register_event('REQ-00419', NULL, 'Permit', 'Promotions', 'T1 step one', 9999201, v_a);
  SAVEPOINT sp_after_step_one;
  prc_register_event('REQ-00419', NULL, 'Permit', 'Promotions', 'T1 step two', 9999202, v_b);
  ROLLBACK TO sp_after_step_one;
  SELECT COUNT(*) INTO v_n FROM event WHERE order_number IN (9999201, 9999202);
  prc_test_record('T01', 'SAVEPOINT / ROLLBACK TO', 'TRANSACTION', 'register A, savepoint, register B, rollback to savepoint',
                  '1 event left (A)', v_n || ' event left' || CASE WHEN v_n = 1 THEN ' (A)' END);
  ROLLBACK;
  SELECT COUNT(*) INTO v_n FROM event WHERE order_number IN (9999201, 9999202);
  prc_test_record('T02', 'ROLLBACK', 'TRANSACTION', 'full rollback afterwards', '0', TO_CHAR(v_n));
END;
/

PROMPT ===== T2 a failure part-way leaves the data unchanged
SELECT (SELECT COUNT(*) FROM event) AS events_before, (SELECT COUNT(*) FROM reservation) AS reservations_before,
       (SELECT COUNT(*) FROM organization) AS organizations_before FROM dual;
DECLARE
  v_event_id  event.event_id%TYPE;
  v_made      PLS_INTEGER;
  v_base      DATE := TRUNC(SYSDATE) + 400;
BEGIN
  -- first facility free, second listed twice -> the second copy fails as a duplicate/busy booking
  pkg_ep_booking.book_event('REQ-00419', 'T2 Org Must Vanish', 'Permit', 'Promotions', 'T2 failing booking', NULL,
                            pkg_ep_booking.t_facility_names('Washington Picnic Grove 01', 'Washington Picnic Grove 01'),
                            v_base, v_base, 'Y', v_event_id, v_made);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('Expected failure: ' || SQLERRM);
END;
/
SELECT (SELECT COUNT(*) FROM event) AS events_after, (SELECT COUNT(*) FROM reservation) AS reservations_after,
       (SELECT COUNT(*) FROM organization) AS organizations_after,
       (SELECT COUNT(*) FROM organization WHERE organization_name = 'T2 Org Must Vanish') AS t2_org_rows FROM dual;
DECLARE
  v_n    PLS_INTEGER;
  v_org  PLS_INTEGER;
BEGIN
  SELECT COUNT(*) INTO v_n   FROM event WHERE event_name = 'T2 failing booking';
  SELECT COUNT(*) INTO v_org FROM organization WHERE organization_name = 'T2 Org Must Vanish';
  prc_test_record('T03', 'pkg_ep_booking.book_event', 'TRANSACTION', 'same facility twice in one booking',
                  '0 events, 0 orgs left', v_n || ' events, ' || v_org || ' orgs left');
END;
/

PROMPT ===== T3 COMMIT makes it permanent (then clean up and COMMIT again)
DECLARE
  v_event_id  event.event_id%TYPE;
  v_made      PLS_INTEGER;
BEGIN
  pkg_ep_booking.book_event('REQ-00419', NULL, 'Permit', 'Promotions', 'T3 committed booking', 9999301,
                            pkg_ep_booking.t_facility_names('Washington Picnic Grove 01'),
                            TRUNC(SYSDATE) + 400, TRUNC(SYSDATE) + 400, 'Y', v_event_id, v_made);
  -- the caller decides: the whole booking is now permanent
  COMMIT;
END;
/
-- too late: a rollback cannot undo committed work
ROLLBACK;
SELECT COUNT(*) AS t3_reservations_after_commit_and_rollback
  -- 1
  FROM reservation r JOIN event e ON e.event_id = r.event_id WHERE e.order_number = 9999301;
DECLARE
  v_n PLS_INTEGER;
BEGIN
  SELECT COUNT(*) INTO v_n FROM reservation r JOIN event e ON e.event_id = r.event_id WHERE e.order_number = 9999301;
  prc_test_record('T04', 'COMMIT', 'TRANSACTION', 'commit, then rollback', '1 reservation kept', v_n || ' reservation kept');
  -- ON DELETE CASCADE removes its reservation
  DELETE FROM event WHERE order_number = 9999301;
  COMMIT;
END;
/

PROMPT ===== End point (must equal the starting point)
SELECT (SELECT COUNT(*) FROM event) AS events, (SELECT COUNT(*) FROM reservation) AS reservations,
       (SELECT COUNT(*) FROM organization) AS organizations FROM dual;
SPOOL OFF
