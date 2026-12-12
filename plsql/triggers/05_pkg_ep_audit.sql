-- =====================================================================
-- Student : Yvan Kenny RUHUMURIZA   | Student ID : 29179
-- Group   : Tuesday (tue)           | Project    : EventPulse
-- Phase VI - Script 05 : PKG_EP_AUDIT - writes AUDIT_LOG
-- Run as  : yvan_admin in tue_29179_yvan_eventpulse_db
-- =====================================================================
-- Problem : when an action is DENIED the trigger raises an error and
--           Oracle rolls the statement back. An ordinary INSERT into
--           AUDIT_LOG made by the trigger would be rolled back with it,
--           and the denied attempt would leave no trace.
-- Answer  : both subprograms are AUTONOMOUS TRANSACTIONS. They run in
--           their own transaction and COMMIT only the audit row, so the
--           row stays whatever happens to the user's transaction
--           (denied statement, later ROLLBACK, failed procedure).
-- Note    : the same is true for ALLOWED rows: if the user later rolls
--           back, the log still shows the attempt. The log records
--           ATTEMPTS, which is what the rule asks for.
-- =====================================================================

SET ECHO ON
@database/_check_pdb.sql

CREATE OR REPLACE PACKAGE pkg_ep_audit AUTHID DEFINER IS

  -- record one attempt; returns the audit_id so the caller can complete it
  FUNCTION log_attempt (
    p_table_name    IN audit_log.table_name%TYPE,
    p_operation     IN audit_log.operation%TYPE,
    p_result        IN audit_log.result%TYPE,
    p_reason        IN audit_log.reason%TYPE,
    p_rows_affected IN audit_log.rows_affected%TYPE DEFAULT NULL
  ) RETURN audit_log.audit_id%TYPE;

  -- complete an attempt after the statement: rows changed, and (if a
  -- later check refused it) the new result and reason
  PROCEDURE close_attempt (
    p_audit_id      IN audit_log.audit_id%TYPE,
    p_rows_affected IN audit_log.rows_affected%TYPE,
    p_result        IN audit_log.result%TYPE DEFAULT NULL,
    p_reason        IN audit_log.reason%TYPE DEFAULT NULL
  );

END pkg_ep_audit;
/
SHOW ERRORS PACKAGE pkg_ep_audit

CREATE OR REPLACE PACKAGE BODY pkg_ep_audit IS

  FUNCTION log_attempt (
    p_table_name    IN audit_log.table_name%TYPE,
    p_operation     IN audit_log.operation%TYPE,
    p_result        IN audit_log.result%TYPE,
    p_reason        IN audit_log.reason%TYPE,
    p_rows_affected IN audit_log.rows_affected%TYPE DEFAULT NULL
  ) RETURN audit_log.audit_id%TYPE
  IS
    PRAGMA AUTONOMOUS_TRANSACTION;
    v_id  audit_log.audit_id%TYPE;
  BEGIN
    INSERT INTO audit_log (checked_date, simulated, table_name, operation, result, reason, rows_affected)
    VALUES (pkg_ep_clock.today, pkg_ep_clock.is_simulated, p_table_name, p_operation, p_result,
            SUBSTR(p_reason, 1, 400), p_rows_affected)
    RETURNING audit_id INTO v_id;
    -- commits ONLY the audit row
    COMMIT;
    RETURN v_id;
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK;
      -- never let a logging failure pass silently: the protected change must not happen unlogged
      RAISE_APPLICATION_ERROR(pkg_ep_const.gc_err_unexpected, 'Audit log could not be written: ' || SQLERRM);
  END log_attempt;

  PROCEDURE close_attempt (
    p_audit_id      IN audit_log.audit_id%TYPE,
    p_rows_affected IN audit_log.rows_affected%TYPE,
    p_result        IN audit_log.result%TYPE DEFAULT NULL,
    p_reason        IN audit_log.reason%TYPE DEFAULT NULL
  )
  IS
    PRAGMA AUTONOMOUS_TRANSACTION;
  BEGIN
    UPDATE audit_log
       SET rows_affected = p_rows_affected,
           result        = NVL(p_result, result),
           reason        = NVL(SUBSTR(p_reason, 1, 400), reason)
     WHERE audit_id = p_audit_id;
    COMMIT;
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK;
      RAISE_APPLICATION_ERROR(pkg_ep_const.gc_err_unexpected, 'Audit log could not be completed: ' || SQLERRM);
  END close_attempt;

END pkg_ep_audit;
/
SHOW ERRORS PACKAGE BODY pkg_ep_audit
