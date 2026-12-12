-- =====================================================================
-- Student : Yvan Kenny RUHUMURIZA   | Student ID : 29179
-- Group   : Tuesday (tue)           | Project    : EventPulse
-- Phase VI - audit log queries
-- Run as  : yvan_admin or a user with EP_MANAGER_ROLE (prefix yvan_admin.)
-- Output  : SPOOL screenshots/phase6_audit_queries.txt
-- =====================================================================
SET ECHO ON LINESIZE 220 PAGESIZE 100
@database/_check_pdb.sql
SPOOL screenshots/phase6_audit_queries.txt
COLUMN db_user FORMAT A14
COLUMN table_name FORMAT A26
COLUMN reason FORMAT A70 WORD_WRAPPED

-- 1. the 30 most recent attempts
SELECT * FROM (
  SELECT audit_id, db_user, TO_CHAR(action_time, 'YYYY-MM-DD HH24:MI:SS') AS action_time,
         TO_CHAR(checked_date, 'Dy YYYY-MM-DD', 'NLS_DATE_LANGUAGE=ENGLISH') AS checked_day, simulated,
         table_name, operation, result, rows_affected, reason
    FROM audit_log ORDER BY audit_id DESC)
 WHERE ROWNUM <= 30;

-- 2. allowed vs denied per user
SELECT db_user,
       SUM(CASE WHEN result = 'ALLOWED' THEN 1 ELSE 0 END) AS allowed,
       SUM(CASE WHEN result = 'DENIED'  THEN 1 ELSE 0 END) AS denied,
       MAX(action_time) AS last_attempt
  FROM audit_log GROUP BY db_user ORDER BY denied DESC;

-- 3. denied attempts per table and operation, with the most common reason
SELECT table_name, operation, COUNT(*) AS denied,
       STATS_MODE(SUBSTR(reason, INSTR(reason, ' is ') + 4)) AS most_common_reason
  FROM audit_log WHERE result = 'DENIED'
 GROUP BY table_name, operation ORDER BY denied DESC;

-- 4. attempts per day of the week (real dates only: simulated test rows excluded)
SELECT TO_CHAR(checked_date, 'Dy', 'NLS_DATE_LANGUAGE=ENGLISH') AS day, result, COUNT(*) AS attempts
  FROM audit_log WHERE simulated = 'N'
 GROUP BY TO_CHAR(checked_date, 'Dy', 'NLS_DATE_LANGUAGE=ENGLISH'), TO_CHAR(checked_date, 'D'), result
 ORDER BY TO_CHAR(checked_date, 'D'), result;

-- 5. who used the test clock (should only ever be the owner)
SELECT db_user, COUNT(*) AS simulated_attempts, MIN(action_time) AS first_use, MAX(action_time) AS last_use
  FROM audit_log WHERE simulated = 'Y' GROUP BY db_user;

-- 6. double-booking refusals caught by the compound trigger
SELECT audit_id, db_user, action_time, operation, rows_affected, reason
  FROM audit_log WHERE reason LIKE 'double booking%' ORDER BY audit_id;

-- 7. rows changed per allowed statement (large numbers = bulk jobs)
SELECT table_name, operation, COUNT(*) AS statements, SUM(rows_affected) AS rows_changed, MAX(rows_affected) AS largest
  FROM audit_log WHERE result = 'ALLOWED' AND rows_affected IS NOT NULL
 GROUP BY table_name, operation ORDER BY rows_changed DESC;
SPOOL OFF
