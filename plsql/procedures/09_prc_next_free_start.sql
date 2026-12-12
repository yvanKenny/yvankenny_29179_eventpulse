-- =====================================================================
-- Student : Yvan Kenny RUHUMURIZA   | Student ID : 29179
-- Group   : Tuesday (tue)           | Project    : EventPulse
-- Phase V - Script 09 : PRC_NEXT_FREE_START  (IN OUT parameter)
-- Run as  : yvan_admin in tue_29179_yvan_eventpulse_db
-- =====================================================================
-- Task    : the "No" branch of "Venue free?" in the Phase I process:
--           instead of only refusing, offer the organizer the first date
--           the facility is free for the number of days they need.
-- Params  : IN     p_facility_name, p_days (how many days are needed),
--                  p_exclusive_use (default Y)
--           IN OUT p_start_date - in: the earliest date the organizer
--                  wants; out: the first date from which the facility is
--                  free for p_days days. One parameter carries the request
--                  in and the answer out.
-- Rules   : searches at most pkg_ep_const.gc_search_limit_days ahead;
--           p_days between 1 and gc_max_span_days + 1.
-- Changes : nothing (no transaction needed).
-- Errors  : -20008 bad number of days   -20002 no start date
--           -20001 unknown facility     -20009 nothing free in the window
-- =====================================================================

SET ECHO ON
@database/_check_pdb.sql

CREATE OR REPLACE PROCEDURE prc_next_free_start (
  p_facility_name  IN     facility.facility_name%TYPE,
  p_days           IN     PLS_INTEGER,
  p_start_date     IN OUT reservation.start_date%TYPE,
  p_exclusive_use  IN     reservation.exclusive_use%TYPE DEFAULT pkg_ep_const.gc_yes
)
IS
  v_facility_id  facility.facility_id%TYPE;
  v_try          reservation.start_date%TYPE;
  v_wanted       reservation.start_date%TYPE := TRUNC(p_start_date);
BEGIN
  IF p_days IS NULL OR p_days < 1 OR p_days > pkg_ep_const.gc_max_span_days + 1 THEN
    RAISE_APPLICATION_ERROR(pkg_ep_const.gc_err_invalid_input,
      'Number of days must be between 1 and ' || (pkg_ep_const.gc_max_span_days + 1) || '.');
  END IF;
  IF v_wanted IS NULL THEN
    RAISE_APPLICATION_ERROR(pkg_ep_const.gc_err_invalid_dates, 'Give the earliest start date you want.');
  END IF;

  v_facility_id := fn_get_facility_id(p_facility_name);

  FOR i IN 0 .. pkg_ep_const.gc_search_limit_days LOOP
    v_try := v_wanted + i;
    IF fn_facility_is_free(v_facility_id, v_try, v_try + p_days - 1, p_exclusive_use) = pkg_ep_const.gc_yes THEN
      -- the answer goes back through the IN OUT parameter
      p_start_date := v_try;
      RETURN;
    END IF;
  END LOOP;

  RAISE_APPLICATION_ERROR(pkg_ep_const.gc_err_no_free_date,
    p_facility_name || ' has no free ' || p_days || '-day slot in the ' ||
    pkg_ep_const.gc_search_limit_days || ' days after ' || TO_CHAR(v_wanted, 'YYYY-MM-DD') || '.');
EXCEPTION
  WHEN pkg_ep_const.e_invalid_input OR pkg_ep_const.e_invalid_dates
    OR pkg_ep_const.e_facility_not_found OR pkg_ep_const.e_no_free_date THEN
    -- p_start_date keeps its input value
    RAISE;
  WHEN OTHERS THEN
    RAISE_APPLICATION_ERROR(pkg_ep_const.gc_err_unexpected, 'Could not search for a free date: ' || SQLERRM);
END prc_next_free_start;
/
SHOW ERRORS PROCEDURE prc_next_free_start
