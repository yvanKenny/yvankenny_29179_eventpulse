-- =====================================================================
-- Student : Yvan Kenny RUHUMURIZA   | Student ID : 29179
-- Group   : Tuesday (tue)           | Project    : EventPulse
-- Phase VI - Script 09 : TRG_AUDIT_LOG_APPEND_ONLY (simple row trigger)
-- Run as  : yvan_admin in tue_29179_yvan_eventpulse_db
-- =====================================================================
-- An audit log that can be edited proves nothing. This trigger:
--   * refuses every DELETE;
--   * allows ONE update per row, made by pkg_ep_audit.close_attempt:
--     filling rows_affected (still NULL) and possibly result/reason;
--   * refuses any change to who / when / which table / which operation.
-- Employees have no privilege on AUDIT_LOG except managers (SELECT).
-- The owner could still disable the trigger: that is DDL, visible in
-- USER_TRIGGERS / LAST_DDL_TIME; a production system would also send the
-- log to Oracle Unified Auditing or a separate server.
-- =====================================================================

SET ECHO ON
@database/_check_pdb.sql

CREATE OR REPLACE TRIGGER trg_audit_log_append_only
  BEFORE UPDATE OR DELETE ON audit_log
  FOR EACH ROW
BEGIN
  IF DELETING THEN
    RAISE_APPLICATION_ERROR(-20102, 'The audit log is append-only: rows cannot be deleted.');
  END IF;

  IF :OLD.rows_affected IS NOT NULL
     OR UPDATING('DB_USER') OR UPDATING('OS_USER') OR UPDATING('CLIENT_HOST') OR UPDATING('CLIENT_MODULE')
     OR UPDATING('ACTION_TIME') OR UPDATING('CHECKED_DATE') OR UPDATING('SIMULATED')
     OR UPDATING('TABLE_NAME') OR UPDATING('OPERATION') THEN
    RAISE_APPLICATION_ERROR(-20102, 'The audit log is append-only: audit row ' || :OLD.audit_id || ' cannot be changed.');
  END IF;
END;
/
SHOW ERRORS TRIGGER trg_audit_log_append_only
