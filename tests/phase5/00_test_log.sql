-- =====================================================================
-- Student : Yvan Kenny RUHUMURIZA   | Student ID : 29179
-- Group   : Tuesday (tue)           | Project    : EventPulse
-- Phase V - Tests 00 : where test results are recorded
-- Run as  : yvan_admin in tue_29179_yvan_eventpulse_db (after plsql/run_all.sql)
-- =====================================================================
-- TEST_LOG keeps one row per test run: id, subprogram, kind
-- (NORMAL / EDGE / INVALID / TRANSACTION), input, EXPECTED, ACTUAL and
-- PASS/FAIL, so a reader can compare expected with actual.
-- PRC_TEST_RECORD is an AUTONOMOUS TRANSACTION: it commits the log row
-- on its own, so the result survives even though every test script
-- ends with ROLLBACK to leave the project data unchanged.
-- Errors are recorded as 'ORA' || SQLCODE, e.g. ORA-20003.
-- =====================================================================

SET ECHO ON
@database/_check_pdb.sql

BEGIN
  EXECUTE IMMEDIATE 'DROP TABLE test_log PURGE';
EXCEPTION
  WHEN OTHERS THEN IF SQLCODE <> -942 THEN RAISE; END IF;
END;
/

CREATE TABLE test_log (
  log_id      NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_test_log PRIMARY KEY,
  test_id     VARCHAR2(10)   CONSTRAINT nn_test_log_test_id NOT NULL,
  subprogram  VARCHAR2(60)   CONSTRAINT nn_test_log_subprogram NOT NULL,
  test_kind   VARCHAR2(12)   CONSTRAINT nn_test_log_kind NOT NULL,
  input_desc  VARCHAR2(400),
  expected    VARCHAR2(400),
  actual      VARCHAR2(400),
  result      VARCHAR2(4)    CONSTRAINT nn_test_log_result NOT NULL,
  run_at      TIMESTAMP      DEFAULT SYSTIMESTAMP CONSTRAINT nn_test_log_run_at NOT NULL,
  CONSTRAINT ck_test_log_kind   CHECK (test_kind IN ('NORMAL','EDGE','INVALID','TRANSACTION')),
  CONSTRAINT ck_test_log_result CHECK (result IN ('PASS','FAIL'))
) TABLESPACE eventpulse_data;

CREATE OR REPLACE PROCEDURE prc_test_record (
  p_test_id     IN test_log.test_id%TYPE,
  p_subprogram  IN test_log.subprogram%TYPE,
  p_kind        IN test_log.test_kind%TYPE,
  p_input       IN test_log.input_desc%TYPE,
  p_expected    IN test_log.expected%TYPE,
  p_actual      IN test_log.actual%TYPE
)
IS
  PRAGMA AUTONOMOUS_TRANSACTION;
  v_result  test_log.result%TYPE;
BEGIN
  v_result := CASE WHEN NVL(p_expected, 'NULL') = NVL(p_actual, 'NULL') THEN 'PASS' ELSE 'FAIL' END;
  INSERT INTO test_log (test_id, subprogram, test_kind, input_desc, expected, actual, result)
  VALUES (p_test_id, p_subprogram, p_kind, SUBSTR(p_input, 1, 400),
          SUBSTR(NVL(p_expected, 'NULL'), 1, 400), SUBSTR(NVL(p_actual, 'NULL'), 1, 400), v_result);
  -- commits ONLY this log row
  COMMIT;
  DBMS_OUTPUT.PUT_LINE(RPAD(p_test_id, 5) || RPAD(v_result, 6) || RPAD(p_kind, 12) ||
                       p_subprogram || ' | expected ' || NVL(p_expected, 'NULL') || ' | actual ' || NVL(p_actual, 'NULL'));
EXCEPTION
  WHEN OTHERS THEN
    ROLLBACK;
    RAISE_APPLICATION_ERROR(-20098, 'Could not record test ' || p_test_id || ': ' || SQLERRM);
END prc_test_record;
/
SHOW ERRORS PROCEDURE prc_test_record
