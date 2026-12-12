-- =====================================================================
-- Student : Yvan Kenny RUHUMURIZA   | Student ID : 29179
-- Group   : Tuesday (tue)           | Project    : EventPulse
-- Phase V - Tests 05 : the recorded results, expected vs actual
-- Output  : SPOOL screenshots/phase5_test_report.txt
-- =====================================================================

SET ECHO OFF LINESIZE 230 PAGESIZE 200
@database/_check_pdb.sql
SPOOL screenshots/phase5_test_report.txt

COLUMN test_id    FORMAT A5
COLUMN subprogram FORMAT A38
COLUMN test_kind  FORMAT A11
COLUMN input_desc FORMAT A52 WORD_WRAPPED
COLUMN expected   FORMAT A30 WORD_WRAPPED
COLUMN actual     FORMAT A30 WORD_WRAPPED

PROMPT ===== Latest result of every test
SELECT test_id, subprogram, test_kind, input_desc, expected, actual, result
  FROM (SELECT t.*, ROW_NUMBER() OVER (PARTITION BY test_id ORDER BY run_at DESC, log_id DESC) AS rn FROM test_log t)
 WHERE rn = 1
 ORDER BY SUBSTR(test_id, 1, 1), TO_NUMBER(SUBSTR(test_id, 2));

PROMPT ===== Summary per subprogram (every subprogram needs NORMAL, EDGE and INVALID tests)
SELECT subprogram,
       SUM(CASE WHEN test_kind = 'NORMAL'      THEN 1 ELSE 0 END) AS normal,
       SUM(CASE WHEN test_kind = 'EDGE'        THEN 1 ELSE 0 END) AS edge,
       SUM(CASE WHEN test_kind = 'INVALID'     THEN 1 ELSE 0 END) AS invalid,
       SUM(CASE WHEN test_kind = 'TRANSACTION' THEN 1 ELSE 0 END) AS transaction,
       SUM(CASE WHEN result = 'PASS' THEN 1 ELSE 0 END) AS passed,
       SUM(CASE WHEN result = 'FAIL' THEN 1 ELSE 0 END) AS failed
  FROM (SELECT t.*, ROW_NUMBER() OVER (PARTITION BY test_id ORDER BY run_at DESC, log_id DESC) AS rn FROM test_log t)
 WHERE rn = 1
 GROUP BY subprogram ORDER BY subprogram;

PROMPT ===== Overall
SELECT COUNT(*) AS tests, SUM(CASE WHEN result = 'PASS' THEN 1 ELSE 0 END) AS passed,
       SUM(CASE WHEN result = 'FAIL' THEN 1 ELSE 0 END) AS failed
  FROM (SELECT t.*, ROW_NUMBER() OVER (PARTITION BY test_id ORDER BY run_at DESC, log_id DESC) AS rn FROM test_log t)
 WHERE rn = 1;
SPOOL OFF
