-- =====================================================================
-- Student : Yvan Kenny RUHUMURIZA   | Student ID : 29179
-- Group   : Tuesday (tue)           | Project    : EventPulse
-- Phase VI - Script 02 : PKG_EP_CLOCK - "today" for the DML rule
-- Run as  : yvan_admin in tue_29179_yvan_eventpulse_db
-- =====================================================================
-- Problem : the rule depends on the current date, but weekend and
--           holiday behaviour must be tested on a normal weekday.
-- Answer  : the rule never calls SYSDATE directly; it asks
--           pkg_ep_clock.today. Normally that is TRUNC(SYSDATE). The
--           schema owner may set a test date FOR THE OWNER'S OWN SESSION ONLY
--           (a package variable lives in one session):
--             EXEC pkg_ep_clock.set_test_date(DATE '2026-12-12');  -- a Saturday
-- Safety  : - the package is not granted to any employee role;
--           - even so, the test date is ignored for anyone except the
--             owner, and set_test_date refuses them (-20101);
--           - every audit row records checked_date and simulated = 'Y',
--             so a simulated date can never hide in the audit log.
-- Alternative considered: ALTER SYSTEM SET FIXED_DATE changes the date
--           for the whole database and every user, so it was rejected.
-- =====================================================================

SET ECHO ON
@database/_check_pdb.sql

CREATE OR REPLACE PACKAGE pkg_ep_clock AUTHID DEFINER IS
  PROCEDURE set_test_date (p_date IN DATE);
  PROCEDURE clear_test_date;
  FUNCTION  today        RETURN DATE;
  FUNCTION  is_simulated RETURN VARCHAR2;     -- 'Y' when today comes from a test date
END pkg_ep_clock;
/
SHOW ERRORS PACKAGE pkg_ep_clock

CREATE OR REPLACE PACKAGE BODY pkg_ep_clock IS

  -- private: NULL = use the real date
  g_test_date  DATE;

  -- private: only the schema owner may simulate a date
  FUNCTION caller_is_owner RETURN BOOLEAN IS
  BEGIN
    RETURN SYS_CONTEXT('USERENV', 'SESSION_USER') = $$PLSQL_UNIT_OWNER;
  END caller_is_owner;

  PROCEDURE set_test_date (p_date IN DATE) IS
  BEGIN
    IF NOT caller_is_owner THEN
      RAISE_APPLICATION_ERROR(pkg_ep_const.gc_err_not_owner,
        'Only the schema owner may set a test date. Your changes always use the real date.');
    END IF;
    IF p_date IS NULL THEN
      RAISE_APPLICATION_ERROR(pkg_ep_const.gc_err_invalid_dates, 'Give a test date, or call clear_test_date.');
    END IF;
    g_test_date := TRUNC(p_date);
    DBMS_OUTPUT.PUT_LINE('[clock] test date set to ' ||
      TO_CHAR(g_test_date, 'Dy YYYY-MM-DD', 'NLS_DATE_LANGUAGE=ENGLISH') || ' for this session only.');
  END set_test_date;

  PROCEDURE clear_test_date IS
  BEGIN
    g_test_date := NULL;
    DBMS_OUTPUT.PUT_LINE('[clock] back to the real date.');
  END clear_test_date;

  FUNCTION today RETURN DATE IS
  BEGIN
    IF g_test_date IS NOT NULL AND caller_is_owner THEN
      RETURN g_test_date;
    END IF;
    RETURN TRUNC(SYSDATE);
  END today;

  FUNCTION is_simulated RETURN VARCHAR2 IS
  BEGIN
    RETURN CASE WHEN g_test_date IS NOT NULL AND caller_is_owner THEN 'Y' ELSE 'N' END;
  END is_simulated;

END pkg_ep_clock;
/
SHOW ERRORS PACKAGE BODY pkg_ep_clock
