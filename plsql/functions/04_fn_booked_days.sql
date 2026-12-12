-- =====================================================================
-- Student : Yvan Kenny RUHUMURIZA   | Student ID : 29179
-- Group   : Tuesday (tue)           | Project    : EventPulse
-- Phase V - Script 04 : FN_BOOKED_DAYS  (CALCULATION function)
-- Run as  : yvan_admin in tue_29179_yvan_eventpulse_db
-- =====================================================================
-- Problem : managers ask "how busy was this facility in this period?"
--           Returns the number of booked days of a facility between
--           p_from and p_to (both included), counting only the part of
--           each reservation that falls inside the period and only
--           statuses that occupy the facility.
--           A 3-day booking from 30 May to 1 June counts 2 days in June.
-- Called  : utilisation reports, SQL (SELECT facility_name,
--           fn_booked_days(facility_id, DATE '2019-06-01', DATE '2019-06-30') FROM facility).
-- Errors  : NULL / reversed period -> -20002 e_invalid_dates
-- Note    : overlapping shared bookings are counted once each, so the
--           result can exceed the number of days in the period.
-- =====================================================================

SET ECHO ON
@database/_check_pdb.sql

CREATE OR REPLACE FUNCTION fn_booked_days (
  p_facility_id  IN reservation.facility_id%TYPE,
  p_from         IN DATE,
  p_to           IN DATE
) RETURN NUMBER
IS
  v_days  NUMBER;
BEGIN
  IF p_from IS NULL OR p_to IS NULL OR TRUNC(p_to) < TRUNC(p_from) THEN
    RAISE_APPLICATION_ERROR(pkg_ep_const.gc_err_invalid_dates,
      'The period must have a start and an end, and the end may not be before the start.');
  END IF;

  SELECT NVL(SUM(LEAST(r.end_date, TRUNC(p_to)) - GREATEST(r.start_date, TRUNC(p_from)) + 1), 0)
    INTO v_days
    FROM reservation r
    JOIN permit_status s ON s.status_code = r.status_code
   WHERE r.facility_id = p_facility_id
     AND s.occupies_facility = pkg_ep_const.gc_yes
     AND r.start_date <= TRUNC(p_to)
     AND TRUNC(p_from) <= r.end_date;

  -- 0 for an unknown facility or an empty period: nothing booked
  RETURN v_days;
EXCEPTION
  WHEN VALUE_ERROR THEN               -- predefined: arithmetic/conversion problem
    RAISE_APPLICATION_ERROR(pkg_ep_const.gc_err_unexpected, 'Could not calculate booked days: ' || SQLERRM);
END fn_booked_days;
/
SHOW ERRORS FUNCTION fn_booked_days
