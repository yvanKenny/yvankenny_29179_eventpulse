-- =====================================================================
-- Student : Yvan Kenny RUHUMURIZA   | Student ID : 29179
-- Group   : Tuesday (tue)           | Project    : EventPulse
-- Phase V - Script 07 : PRC_REQUEST_RESERVATION
-- Run as  : yvan_admin in tue_29179_yvan_eventpulse_db
-- =====================================================================
-- Task    : "Venue free?" -> "Reserve venue" in the Phase I process.
--           Reserves one facility for an event, as TENTATIVE, only if
--           the dates are valid and the facility is free.
-- Params  : IN  event id, facility name, start date, end date,
--               exclusive use (default Y)
--           OUT p_reservation_id
-- Rules   : start date not in the past; end >= start;
--           end - start <= pkg_ep_const.gc_max_span_days (366);
--           facility free (fn_facility_is_free).
-- Concurrency: the facility row is locked (SELECT ... FOR UPDATE) before
--           the free check, so two clerks booking the same facility at
--           the same moment are served one after the other and cannot
--           both pass the check.
-- Transaction: SAVEPOINT + ROLLBACK TO on error; no COMMIT.
-- Errors  : -20002 invalid dates   -20001 unknown facility   -20006 unknown event
--           -20003 facility busy   -20007 same event/facility/start twice
--           -20008 exclusive flag not Y/N   -20099 unexpected
--           -20100 passed on unchanged from the Phase VI weekday/holiday trigger
-- =====================================================================

SET ECHO ON
@database/_check_pdb.sql

CREATE OR REPLACE PROCEDURE prc_request_reservation (
  p_event_id        IN  reservation.event_id%TYPE,
  p_facility_name   IN  facility.facility_name%TYPE,
  p_start_date      IN  reservation.start_date%TYPE,
  p_end_date        IN  reservation.end_date%TYPE,
  p_exclusive_use   IN  reservation.exclusive_use%TYPE DEFAULT pkg_ep_const.gc_yes,
  p_reservation_id  OUT reservation.reservation_id%TYPE
)
IS
  v_facility_id  facility.facility_id%TYPE;
  v_start        reservation.start_date%TYPE := TRUNC(p_start_date);
  v_end          reservation.end_date%TYPE   := TRUNC(p_end_date);
  v_exclusive    reservation.exclusive_use%TYPE := UPPER(NVL(p_exclusive_use, pkg_ep_const.gc_yes));
  v_dummy        PLS_INTEGER;
BEGIN
  SAVEPOINT sp_request_reservation;

  -- 1. dates
  IF v_start IS NULL OR v_end IS NULL THEN
    RAISE_APPLICATION_ERROR(pkg_ep_const.gc_err_invalid_dates, 'Start date and end date are required.');
  ELSIF v_start < TRUNC(SYSDATE) THEN
    RAISE_APPLICATION_ERROR(pkg_ep_const.gc_err_invalid_dates,
      'Start date ' || TO_CHAR(v_start, 'YYYY-MM-DD') || ' is in the past.');
  ELSIF v_end < v_start THEN
    RAISE_APPLICATION_ERROR(pkg_ep_const.gc_err_invalid_dates, 'The end date is before the start date.');
  ELSIF v_end - v_start > pkg_ep_const.gc_max_span_days THEN
    RAISE_APPLICATION_ERROR(pkg_ep_const.gc_err_invalid_dates,
      'A reservation may last at most ' || (pkg_ep_const.gc_max_span_days + 1) || ' days.');
  END IF;

  IF v_exclusive NOT IN (pkg_ep_const.gc_yes, pkg_ep_const.gc_no) THEN
    RAISE_APPLICATION_ERROR(pkg_ep_const.gc_err_invalid_input, 'Exclusive use must be Y or N.');
  END IF;

  -- 2. the event must exist
  BEGIN
    SELECT 1 INTO v_dummy FROM event WHERE event_id = p_event_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(pkg_ep_const.gc_err_not_found, 'Event ' || NVL(TO_CHAR(p_event_id), '(empty)') || ' does not exist.');
  END;

  -- 3. facility: name -> id, then lock it while we check and insert
  v_facility_id := fn_get_facility_id(p_facility_name);
  SELECT facility_id INTO v_facility_id FROM facility WHERE facility_id = v_facility_id FOR UPDATE;

  -- 4. "Venue free?"
  IF fn_facility_is_free(v_facility_id, v_start, v_end, v_exclusive) = pkg_ep_const.gc_no THEN
    RAISE_APPLICATION_ERROR(pkg_ep_const.gc_err_facility_busy,
      p_facility_name || ' is already booked between ' || TO_CHAR(v_start, 'YYYY-MM-DD') ||
      ' and ' || TO_CHAR(v_end, 'YYYY-MM-DD') || '. Try prc_next_free_start to find a free date.');
  END IF;

  -- 5. reserve
  INSERT INTO reservation (event_id, facility_id, start_date, end_date, exclusive_use, status_code)
  VALUES (p_event_id, v_facility_id, v_start, v_end, v_exclusive, pkg_ep_const.gc_status_tentative)
  RETURNING reservation_id INTO p_reservation_id;

EXCEPTION
  WHEN pkg_ep_const.e_invalid_dates OR pkg_ep_const.e_invalid_input OR pkg_ep_const.e_not_found
    OR pkg_ep_const.e_facility_not_found OR pkg_ep_const.e_facility_busy OR pkg_ep_const.e_dml_denied THEN
    ROLLBACK TO sp_request_reservation;
    RAISE;
  WHEN DUP_VAL_ON_INDEX THEN                     -- uq_reservation_event_fac_start
    ROLLBACK TO sp_request_reservation;
    RAISE_APPLICATION_ERROR(pkg_ep_const.gc_err_duplicate,
      'Event ' || p_event_id || ' already has ' || p_facility_name || ' starting on ' || TO_CHAR(v_start, 'YYYY-MM-DD') || '.');
  WHEN OTHERS THEN
    ROLLBACK TO sp_request_reservation;
    RAISE_APPLICATION_ERROR(pkg_ep_const.gc_err_unexpected, 'Could not reserve the facility: ' || SQLERRM);
END prc_request_reservation;
/
SHOW ERRORS PROCEDURE prc_request_reservation
