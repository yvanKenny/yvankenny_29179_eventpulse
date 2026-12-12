-- =====================================================================
-- Student : Yvan Kenny RUHUMURIZA   | Student ID : 29179
-- Group   : Tuesday (tue)           | Project    : EventPulse
-- Phase VI - create all Phase VI objects in order, then check them
-- From the repository folder, as yvan_admin:
--   SQL> @plsql/triggers/run_all.sql
-- Run AFTER Phase IV loading and the Phase V tests: from now on the
-- protected tables refuse changes on weekdays and public holidays.
-- =====================================================================
SET SERVEROUTPUT ON
@plsql/triggers/01_holidays_and_audit_log.sql
@plsql/triggers/02_pkg_ep_clock.sql
@plsql/triggers/03_pkg_ep_holiday.sql
@plsql/triggers/04_fn_is_weekday_or_holiday.sql
@plsql/triggers/05_pkg_ep_audit.sql
@plsql/triggers/06_prc_check_dml_window.sql
@plsql/triggers/07_simple_triggers.sql
@plsql/triggers/08_trg_reservation_compound.sql
@plsql/triggers/09_trg_audit_log_append_only.sql
@plsql/triggers/10_prc_search_facilities.sql
@plsql/triggers/11_security_roles_users.sql

SPOOL screenshots/phase6_objects.txt
EXEC DBMS_UTILITY.COMPILE_SCHEMA(schema => USER, compile_all => FALSE);
COLUMN object_name FORMAT A30
SELECT object_type, object_name, status FROM user_objects
 WHERE object_type IN ('TRIGGER','PACKAGE','PACKAGE BODY','FUNCTION','PROCEDURE')
 ORDER BY object_type, object_name;
-- must be empty
SELECT name, type, line, text FROM user_errors ORDER BY name, sequence;
COLUMN trigger_name FORMAT A30
SELECT trigger_name, trigger_type, triggering_event, table_name, status FROM user_triggers ORDER BY table_name;
SPOOL OFF
