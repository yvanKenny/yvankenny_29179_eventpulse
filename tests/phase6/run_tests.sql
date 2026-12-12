-- =====================================================================
-- Student : Yvan Kenny RUHUMURIZA   | Student ID : 29179
-- Group   : Tuesday (tue)           | Project    : EventPulse
-- Phase VI - run the rule, audit and SQL-injection tests, then the report
-- From the repository folder, as yvan_admin:
--   SQL> @tests/phase6/run_tests.sql
-- Then, separately (it reconnects as other users):
--   SQL> @tests/phase6/03_privilege_tests.sql
-- Needs TEST_LOG / prc_test_record from tests/phase5/00_test_log.sql.
-- =====================================================================
@tests/phase6/01_rule_tests.sql
@tests/phase6/02_sql_injection.sql
@tests/phase5/05_test_report.sql
@queries/audit_log_queries.sql
