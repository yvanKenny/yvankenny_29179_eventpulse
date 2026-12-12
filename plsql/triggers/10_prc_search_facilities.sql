-- =====================================================================
-- Student : Yvan Kenny RUHUMURIZA   | Student ID : 29179
-- Group   : Tuesday (tue)           | Project    : EventPulse
-- Phase VI - Script 10 : PRC_SEARCH_FACILITIES - dynamic SQL without
--                        SQL injection
-- Run as  : yvan_admin in tue_29179_yvan_eventpulse_db
-- =====================================================================
-- The booking screen searches facilities by part of the name, optional
-- park, and a sort chosen by the user. The ORDER BY column cannot be a
-- bind variable, so the query is built as text: the classic place for
-- SQL injection. Protection:
--   1. VALUES are never concatenated: name and park are BIND variables
--      (:b_name, :b_park). Whatever the user types is data, never SQL:
--      x' OR '1'='1 is searched for literally and matches nothing.
--   2. The only text that becomes SQL (the sort) comes from a WHITELIST:
--      NAME / PARK / ID map to fixed column lists; anything else is
--      refused (-20008). User text is never copied into the statement.
--   3. Input length is limited (100 characters).
--   4. The procedure is definer-rights and employees get only EXECUTE on
--      it, not SELECT on the table (least privilege).
-- The vulnerable version is built only inside the test script
-- tests/phase6/02_sql_injection.sql to show the attack, then dropped.
-- =====================================================================

SET ECHO ON
@database/_check_pdb.sql

CREATE OR REPLACE PROCEDURE prc_search_facilities (
  p_name_contains  IN  VARCHAR2,
  p_park_id        IN  facility.park_id%TYPE DEFAULT NULL,
  p_sort_by        IN  VARCHAR2 DEFAULT 'NAME',
  p_result         OUT SYS_REFCURSOR
)
IS
  v_order_by  VARCHAR2(60);
  v_sql       VARCHAR2(1000);
BEGIN
  IF LENGTH(p_name_contains) > 100 THEN
    RAISE_APPLICATION_ERROR(pkg_ep_const.gc_err_invalid_input, 'Search text is limited to 100 characters.');
  END IF;

  -- whitelist: user text chooses, but never becomes, the ORDER BY clause
  v_order_by := CASE UPPER(TRIM(NVL(p_sort_by, 'NAME')))
                  WHEN 'NAME' THEN 'facility_name'
                  WHEN 'PARK' THEN 'park_id, facility_name'
                  WHEN 'ID'   THEN 'facility_id'
                END;
  IF v_order_by IS NULL THEN
    RAISE_APPLICATION_ERROR(pkg_ep_const.gc_err_invalid_input, 'Sort by NAME, PARK or ID.');
  END IF;

  v_sql := 'SELECT facility_id, facility_name, park_id' ||
           '  FROM facility' ||
           ' WHERE UPPER(facility_name) LIKE ''%'' || UPPER(:b_name) || ''%''' ||
           '   AND (:b_park IS NULL OR park_id = :b_park)' ||
           ' ORDER BY ' || v_order_by;

  -- binds by position
  OPEN p_result FOR v_sql USING p_name_contains, p_park_id, p_park_id;
END prc_search_facilities;
/
SHOW ERRORS PROCEDURE prc_search_facilities
