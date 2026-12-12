-- =====================================================================
-- Student : Yvan Kenny RUHUMURIZA   | Student ID : 29179
-- Group   : Tuesday (tue)           | Project    : EventPulse
-- Phase V - Script 99 : prove every PL/SQL object compiled
-- Output  : SPOOL screenshots/phase5_compile_check.txt
-- =====================================================================

SET ECHO ON LINESIZE 200 PAGESIZE 100
@database/_check_pdb.sql
SPOOL screenshots/phase5_compile_check.txt

-- recompile everything that may have been invalidated by a later script
EXEC DBMS_UTILITY.COMPILE_SCHEMA(schema => USER, compile_all => FALSE);

COLUMN object_name FORMAT A30
SELECT object_type, object_name, status, TO_CHAR(last_ddl_time, 'YYYY-MM-DD HH24:MI') AS compiled_at
  FROM user_objects
 WHERE object_type IN ('PROCEDURE','FUNCTION','PACKAGE','PACKAGE BODY')
 ORDER BY object_type, object_name;

PROMPT Expected: 4 FUNCTION, 4 PROCEDURE, 2 PACKAGE, 1 PACKAGE BODY, all VALID
PROMPT (after tests/phase5/00_test_log.sql there is a 5th procedure: PRC_TEST_RECORD)
SELECT COUNT(*) AS plsql_objects,
       SUM(CASE WHEN status = 'VALID' THEN 1 ELSE 0 END) AS valid_objects
  FROM user_objects
 WHERE object_type IN ('PROCEDURE','FUNCTION','PACKAGE','PACKAGE BODY');

PROMPT Compilation errors (must return no rows):
COLUMN text FORMAT A90
SELECT name, type, line, position, text FROM user_errors ORDER BY name, sequence;

-- which subprograms are public in the package (private ones are NOT listed)
SELECT object_name AS package_name, procedure_name AS public_subprogram
  FROM user_procedures WHERE object_name = 'PKG_EP_BOOKING' AND procedure_name IS NOT NULL
 ORDER BY procedure_name;

-- parameters and their modes (IN / OUT / IN OUT)
COLUMN argument_name FORMAT A22
SELECT NVL2(package_name, package_name || '.', '') || object_name AS subprogram,
       position, argument_name, in_out, data_type
  FROM user_arguments
 WHERE object_name IN ('PRC_REGISTER_EVENT','PRC_REQUEST_RESERVATION','PRC_CHANGE_STATUS','PRC_NEXT_FREE_START')
   AND argument_name IS NOT NULL
 ORDER BY subprogram, position;
SPOOL OFF
