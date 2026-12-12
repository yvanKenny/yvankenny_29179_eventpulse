-- =====================================================================
-- Student : Yvan Kenny RUHUMURIZA   | Student ID : 29179
-- Group   : Tuesday (tue)           | Project    : EventPulse
-- Phase V - Script 03 : FN_FACILITY_IS_FREE  (VALIDATION function)
-- Run as  : yvan_admin in tue_29179_yvan_eventpulse_db
-- =====================================================================
-- Problem : the double booking found in Phase II (6,782 facility-days
--           with more than one approved event). Answers the "Venue free?"
--           gateway of the Phase I process: returns 'Y' if the facility
--           can take a booking from p_start_date to p_end_date, else 'N'.
-- Rule    : the facility is busy when another reservation
--             - is for the same facility,
--             - is in a status whose occupies_facility = 'Y',
--             - overlaps the dates (other.start <= my end AND my start <= other.end),
--             - and either of the two bookings is exclusive.
--           Two non-exclusive (shared-use) bookings may overlap.
--           p_ignore_reservation_id lets a reservation check itself
--           (approving or moving it must not clash with itself).
-- Called  : prc_request_reservation, prc_change_status,
--           prc_next_free_start, the app, SQL (returns 'Y'/'N', not BOOLEAN,
--           so it can be used in a SELECT).
-- Errors  : NULL argument / end before start -> -20002 e_invalid_dates
--           unknown facility                 -> -20001 e_facility_not_found
-- =====================================================================

SET ECHO ON
@database/_check_pdb.sql

CREATE OR REPLACE FUNCTION fn_facility_is_free (
  p_facility_id            IN reservation.facility_id%TYPE,
  p_start_date             IN reservation.start_date%TYPE,
  p_end_date               IN reservation.end_date%TYPE,
  p_exclusive_use          IN reservation.exclusive_use%TYPE    DEFAULT pkg_ep_const.gc_yes,
  p_ignore_reservation_id  IN reservation.reservation_id%TYPE   DEFAULT NULL
) RETURN VARCHAR2
IS
  v_dummy    PLS_INTEGER;
  v_clashes  PLS_INTEGER;
BEGIN
  IF p_facility_id IS NULL OR p_start_date IS NULL OR p_end_date IS NULL THEN
    RAISE_APPLICATION_ERROR(pkg_ep_const.gc_err_invalid_dates, 'Facility, start date and end date are all required.');
  END IF;
  IF TRUNC(p_end_date) < TRUNC(p_start_date) THEN
    RAISE_APPLICATION_ERROR(pkg_ep_const.gc_err_invalid_dates,
      'End date ' || TO_CHAR(p_end_date, 'YYYY-MM-DD') || ' is before start date ' || TO_CHAR(p_start_date, 'YYYY-MM-DD') || '.');
  END IF;

  -- NO_DATA_FOUND if unknown
  SELECT 1 INTO v_dummy FROM facility WHERE facility_id = p_facility_id;

  SELECT COUNT(*)
    INTO v_clashes
    FROM reservation r
    JOIN permit_status s ON s.status_code = r.status_code
   WHERE r.facility_id = p_facility_id
     AND s.occupies_facility = pkg_ep_const.gc_yes
     AND r.start_date <= TRUNC(p_end_date)
     AND TRUNC(p_start_date) <= r.end_date
     AND (r.exclusive_use = pkg_ep_const.gc_yes OR p_exclusive_use = pkg_ep_const.gc_yes)
     AND (p_ignore_reservation_id IS NULL OR r.reservation_id <> p_ignore_reservation_id)
     -- one clash is enough to answer
     AND ROWNUM = 1;

  RETURN CASE WHEN v_clashes = 0 THEN pkg_ep_const.gc_yes ELSE pkg_ep_const.gc_no END;
EXCEPTION
  WHEN NO_DATA_FOUND THEN
    RAISE_APPLICATION_ERROR(pkg_ep_const.gc_err_facility_not_found,
      'Facility id ' || p_facility_id || ' does not exist.');
END fn_facility_is_free;
/
SHOW ERRORS FUNCTION fn_facility_is_free
