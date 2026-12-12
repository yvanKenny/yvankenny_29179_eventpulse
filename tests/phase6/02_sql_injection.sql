-- =====================================================================
-- Student : Yvan Kenny RUHUMURIZA   | Student ID : 29179
-- Group   : Tuesday (tue)           | Project    : EventPulse
-- Phase VI - Tests 02 : SQL injection attempt
-- Output  : SPOOL screenshots/phase6_tests_02_sql_injection.txt
-- Run as  : yvan_admin
-- =====================================================================
-- 1. Build a deliberately UNSAFE copy of the search that concatenates the
--    user's text into the SQL (the mistake to avoid).
-- 2. Send the same attacks to the unsafe and to the safe procedure:
--      search text   x' OR '1'='1' --   (filter always true; -- comments out the rest)
--      sort column   facility_name, (SELECT COUNT(*) FROM audit_log)
--                    (runs a query of the attacker's choice)
-- 3. Drop the unsafe copy.
-- Expected: the unsafe one returns all 1,923 facilities and runs the
-- injected sub-query; the safe one returns 0 rows for the text and
-- refuses the sort (-20008).
-- =====================================================================

SET ECHO OFF SERVEROUTPUT ON SIZE UNLIMITED LINESIZE 220
@database/_check_pdb.sql
SPOOL screenshots/phase6_tests_02_sql_injection.txt

-- the WRONG way (test only, dropped at the end)
CREATE OR REPLACE PROCEDURE tmp_search_facilities_unsafe (
  p_name_contains IN VARCHAR2, p_sort_by IN VARCHAR2, p_result OUT SYS_REFCURSOR
) IS
  v_sql VARCHAR2(1000);
BEGIN
  v_sql := 'SELECT facility_id, facility_name, park_id FROM facility ' ||
           'WHERE UPPER(facility_name) LIKE ''%' || UPPER(p_name_contains) || '%'' ' ||   -- user text pasted into SQL
           -- user text pasted into SQL
           'ORDER BY ' || p_sort_by;
  DBMS_OUTPUT.PUT_LINE('UNSAFE SQL sent to Oracle: ' || v_sql);
  OPEN p_result FOR v_sql;
END;
/

DECLARE
  c_attack_text CONSTANT VARCHAR2(100) := 'x'' OR ''1''=''1'' --';
  c_attack_sort CONSTANT VARCHAR2(100) := 'facility_name, (SELECT COUNT(*) FROM audit_log)';
  v_cur       SYS_REFCURSOR;
  v_actual    VARCHAR2(400);
  v_expected  VARCHAR2(400);
  v_all       PLS_INTEGER;

  FUNCTION count_rows (p_cur IN OUT SYS_REFCURSOR) RETURN PLS_INTEGER IS
    v_id    facility.facility_id%TYPE;
    v_name  facility.facility_name%TYPE;
    v_park  facility.park_id%TYPE;
    v_n     PLS_INTEGER := 0;
  BEGIN
    LOOP
      FETCH p_cur INTO v_id, v_name, v_park;
      EXIT WHEN p_cur%NOTFOUND;
      v_n := v_n + 1;
    END LOOP;
    CLOSE p_cur;
    RETURN v_n;
  END count_rows;
BEGIN
  SELECT COUNT(*) INTO v_all FROM facility;
  DBMS_OUTPUT.PUT_LINE('Attack text: ' || c_attack_text);
  DBMS_OUTPUT.PUT_LINE('Attack sort: ' || c_attack_sort);

  -- I01 normal use of the safe procedure
  SELECT COUNT(*) || ' rows' INTO v_expected FROM facility
   WHERE UPPER(facility_name) LIKE '%WASHINGTON PICNIC%' AND park_id = 21;
  BEGIN prc_search_facilities('washington picnic', 21, 'NAME', v_cur); v_actual := count_rows(v_cur) || ' rows';
  EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('I01', 'prc_search_facilities', 'NORMAL', '''washington picnic'', park 21, sort NAME', v_expected, v_actual);

  -- I02 the attack works on the unsafe version (proves the attack is real)
  BEGIN tmp_search_facilities_unsafe(c_attack_text, 'facility_name', v_cur); v_actual := count_rows(v_cur) || ' rows';
  EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('I02', 'tmp_search_facilities_unsafe', 'INVALID', 'text x'' OR ''1''=''1'' -- on the UNSAFE copy',
                  v_all || ' rows', v_actual);

  -- I03 the same attack fails on the safe version: searched literally, nothing matches
  BEGIN prc_search_facilities(c_attack_text, NULL, 'NAME', v_cur); v_actual := count_rows(v_cur) || ' rows';
  EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('I03', 'prc_search_facilities', 'INVALID', 'text x'' OR ''1''=''1'' -- on the SAFE procedure', '0 rows', v_actual);

  -- I04 injected sub-query in the sort runs on the unsafe version
  BEGIN tmp_search_facilities_unsafe('GROVE', c_attack_sort, v_cur); v_actual := 'injected query executed';
        CLOSE v_cur;
  EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('I04', 'tmp_search_facilities_unsafe', 'INVALID', 'sub-query in the sort on the UNSAFE copy',
                  'injected query executed', v_actual);

  -- I05 the safe version refuses anything not on the whitelist
  BEGIN prc_search_facilities('GROVE', NULL, c_attack_sort, v_cur); v_actual := 'accepted';
  EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('I05', 'prc_search_facilities', 'INVALID', 'sub-query in the sort on the SAFE procedure', 'ORA-20008', v_actual);

  -- I06 a statement separator / comment is only text
  BEGIN prc_search_facilities('''; DROP TABLE reservation; --', NULL, 'NAME', v_cur); v_actual := count_rows(v_cur) || ' rows';
  EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('I06', 'prc_search_facilities', 'INVALID', 'text ''; DROP TABLE reservation; --', '0 rows', v_actual);

  -- I07 over-long input
  BEGIN prc_search_facilities(RPAD('A', 150, 'A'), NULL, 'NAME', v_cur); v_actual := 'accepted';
  EXCEPTION WHEN OTHERS THEN v_actual := 'ORA' || SQLCODE; END;
  prc_test_record('I07', 'prc_search_facilities', 'EDGE', '150-character search text', 'ORA-20008', v_actual);
END;
/

DROP PROCEDURE tmp_search_facilities_unsafe;
SELECT COUNT(*) AS reservation_table_still_there FROM reservation;
SPOOL OFF
