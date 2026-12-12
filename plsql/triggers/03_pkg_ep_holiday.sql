-- =====================================================================
-- Student : Yvan Kenny RUHUMURIZA   | Student ID : 29179
-- Group   : Tuesday (tue)           | Project    : EventPulse
-- Phase VI - Script 03 : PKG_EP_HOLIDAY - holidays of the upcoming month
-- Run as  : yvan_admin in tue_29179_yvan_eventpulse_db
-- =====================================================================
-- "Upcoming month" = from the checked day (included) up to the same day
-- one month later (excluded): [p_day, ADD_MONTHS(p_day, 1)).
--   * The window is recomputed from the day being checked, so it rolls
--     forward every day; there is no reset at the end of a month.
--   * ADD_MONTHS handles month ends: 31 Jan -> window ends 28 Feb
--     (29 in a leap year); 31 Dec 2026 -> window ends 31 Jan 2027.
--   * Recurring holidays (is_recurring = 'Y') are moved to their next
--     occurrence on or after p_day: in December, 1 January is taken in
--     the NEXT year, so the window crosses the year end correctly.
-- A day is a holiday when one of the upcoming-month holidays falls on it.
-- =====================================================================

SET ECHO ON
@database/_check_pdb.sql

CREATE OR REPLACE PACKAGE pkg_ep_holiday AUTHID DEFINER IS
  -- name of the holiday on p_day, or NULL
  FUNCTION holiday_on (p_day IN DATE) RETURN holidays.holiday_name%TYPE;
  -- 'YYYY-MM-DD name; YYYY-MM-DD name' for the upcoming month starting at p_day
  FUNCTION upcoming_holidays (p_day IN DATE) RETURN VARCHAR2;
END pkg_ep_holiday;
/
SHOW ERRORS PACKAGE pkg_ep_holiday

CREATE OR REPLACE PACKAGE BODY pkg_ep_holiday IS

  -- private: the holidays of the upcoming month, each at its next occurrence
  CURSOR c_upcoming (cp_day DATE) IS
    SELECT occurrence, holiday_name
      FROM (SELECT h.holiday_name,
                   CASE
                     WHEN h.is_recurring = 'N' THEN h.holiday_date
                     -- same day/month in the checked year, or next year if already past
                     WHEN ADD_MONTHS(h.holiday_date, 12 * (EXTRACT(YEAR FROM cp_day) - EXTRACT(YEAR FROM h.holiday_date))) >= cp_day
                       THEN ADD_MONTHS(h.holiday_date, 12 * (EXTRACT(YEAR FROM cp_day) - EXTRACT(YEAR FROM h.holiday_date)))
                     ELSE ADD_MONTHS(h.holiday_date, 12 * (EXTRACT(YEAR FROM cp_day) - EXTRACT(YEAR FROM h.holiday_date) + 1))
                   END AS occurrence
              FROM holidays h)
     WHERE occurrence >= cp_day
       AND occurrence <  ADD_MONTHS(cp_day, 1)
     ORDER BY occurrence;

  FUNCTION holiday_on (p_day IN DATE) RETURN holidays.holiday_name%TYPE IS
  BEGIN
    IF p_day IS NULL THEN
      RAISE_APPLICATION_ERROR(pkg_ep_const.gc_err_invalid_dates, 'A date is required.');
    END IF;
    FOR h IN c_upcoming(TRUNC(p_day)) LOOP
      IF h.occurrence = TRUNC(p_day) THEN
        RETURN h.holiday_name;
      END IF;
      -- ordered by date: the first one is the only candidate
      EXIT;
    END LOOP;
    RETURN NULL;
  END holiday_on;

  FUNCTION upcoming_holidays (p_day IN DATE) RETURN VARCHAR2 IS
    v_list  VARCHAR2(2000);
  BEGIN
    IF p_day IS NULL THEN
      RAISE_APPLICATION_ERROR(pkg_ep_const.gc_err_invalid_dates, 'A date is required.');
    END IF;
    FOR h IN c_upcoming(TRUNC(p_day)) LOOP
      v_list := v_list || CASE WHEN v_list IS NOT NULL THEN '; ' END ||
                TO_CHAR(h.occurrence, 'YYYY-MM-DD') || ' ' || h.holiday_name;
    END LOOP;
    RETURN v_list;
  END upcoming_holidays;

END pkg_ep_holiday;
/
SHOW ERRORS PACKAGE BODY pkg_ep_holiday

SELECT pkg_ep_holiday.upcoming_holidays(TRUNC(SYSDATE)) AS holidays_in_the_upcoming_month FROM dual;
