-- =====================================================================
-- Student : Yvan Kenny RUHUMURIZA   | Student ID : 29179
-- Group   : Tuesday (tue)           | Project    : EventPulse
-- Phase VI - Script 06 : PRC_CHECK_DML_WINDOW - the one place the rule
--                        is applied; every trigger calls it
-- Run as  : yvan_admin in tue_29179_yvan_eventpulse_db
-- =====================================================================
-- Logs the attempt (ALLOWED or DENIED) through the autonomous
-- pkg_ep_audit, then, when the day is forbidden, raises -20100 with a
-- message that says what was refused, why, and when it is allowed.
-- p_audit_id OUT lets the compound trigger complete the same audit row
-- with the number of rows changed.
-- =====================================================================

SET ECHO ON
@database/_check_pdb.sql

CREATE OR REPLACE PROCEDURE prc_check_dml_window (
  p_table_name  IN  audit_log.table_name%TYPE,
  p_operation   IN  audit_log.operation%TYPE,
  p_audit_id    OUT audit_log.audit_id%TYPE
)
IS
  v_reason  VARCHAR2(400);
BEGIN
  v_reason := fn_restriction_reason(pkg_ep_clock.today);

  IF v_reason IS NOT NULL THEN
    p_audit_id := pkg_ep_audit.log_attempt(p_table_name, p_operation, 'DENIED', v_reason);
    RAISE_APPLICATION_ERROR(pkg_ep_const.gc_err_dml_denied,
      p_operation || ' on ' || p_table_name || ' refused: ' || v_reason ||
      ' Changes are allowed only on Saturdays and Sundays that are not public holidays.');
  END IF;

  p_audit_id := pkg_ep_audit.log_attempt(p_table_name, p_operation, 'ALLOWED',
                  'weekend day, no public holiday');
END prc_check_dml_window;
/
SHOW ERRORS PROCEDURE prc_check_dml_window
