-- =====================================================================
-- Student : Yvan Kenny RUHUMURIZA   | Student ID : 29179
-- Group   : Tuesday (tue)           | Project    : EventPulse
-- Phase VI - Script 04 : the rule functions
--   FN_RESTRICTION_REASON    why changes are forbidden on a day (NULL = allowed)
--   FN_IS_WEEKDAY_OR_HOLIDAY 'Y' if the day is a weekday or a holiday, else 'N'
-- Run as  : yvan_admin in tue_29179_yvan_eventpulse_db
-- =====================================================================
-- Rule: no INSERT/UPDATE/DELETE Monday-Friday, nor on a public holiday
--       of the upcoming month (pkg_ep_holiday). Saturday and Sunday that
--       are not holidays are the only days changes are allowed.
-- p_day defaults to pkg_ep_clock.today (the real date unless the owner
-- set a test date).
-- Weekday test uses TO_CHAR(..., 'DY', 'NLS_DATE_LANGUAGE=ENGLISH') so it
-- gives SAT/SUN whatever language the session uses (TO_CHAR(d,'D') would
-- depend on NLS_TERRITORY: in the US Sunday is 1, in Rwanda/Europe Monday is 1).
-- =====================================================================

SET ECHO ON
@database/_check_pdb.sql

CREATE OR REPLACE FUNCTION fn_restriction_reason (
  p_day IN DATE DEFAULT NULL
) RETURN VARCHAR2
IS
  v_day      DATE := TRUNC(NVL(p_day, pkg_ep_clock.today));
  v_weekday  BOOLEAN;
  v_holiday  holidays.holiday_name%TYPE;
  v_label    VARCHAR2(40);
BEGIN
  v_weekday := TO_CHAR(v_day, 'DY', 'NLS_DATE_LANGUAGE=ENGLISH') NOT IN ('SAT', 'SUN');
  v_holiday := pkg_ep_holiday.holiday_on(v_day);
  v_label   := TRIM(TO_CHAR(v_day, 'Day', 'NLS_DATE_LANGUAGE=ENGLISH')) || ' ' || TO_CHAR(v_day, 'YYYY-MM-DD');

  IF v_weekday AND v_holiday IS NOT NULL THEN
    RETURN v_label || ' is a weekday and a public holiday (' || v_holiday || ').';
  ELSIF v_holiday IS NOT NULL THEN
    RETURN v_label || ' is a public holiday (' || v_holiday || ').';
  ELSIF v_weekday THEN
    RETURN v_label || ' is a weekday.';
  END IF;
  -- weekend, no holiday: allowed
  RETURN NULL;
END fn_restriction_reason;
/
SHOW ERRORS FUNCTION fn_restriction_reason

CREATE OR REPLACE FUNCTION fn_is_weekday_or_holiday (
  p_day IN DATE DEFAULT NULL
) RETURN VARCHAR2
IS
BEGIN
  RETURN CASE WHEN fn_restriction_reason(p_day) IS NULL THEN pkg_ep_const.gc_no ELSE pkg_ep_const.gc_yes END;
END fn_is_weekday_or_holiday;
/
SHOW ERRORS FUNCTION fn_is_weekday_or_holiday

-- today, and the next 14 days
SELECT TO_CHAR(d, 'Dy YYYY-MM-DD', 'NLS_DATE_LANGUAGE=ENGLISH') AS day,
       fn_is_weekday_or_holiday(d) AS restricted, fn_restriction_reason(d) AS reason
  FROM (SELECT TRUNC(SYSDATE) + LEVEL - 1 AS d FROM dual CONNECT BY LEVEL <= 14);
