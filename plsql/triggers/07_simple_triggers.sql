-- =====================================================================
-- Student : Yvan Kenny RUHUMURIZA   | Student ID : 29179
-- Group   : Tuesday (tue)           | Project    : EventPulse
-- Phase VI - Script 07 : simple triggers (one per protected table)
-- Run as  : yvan_admin in tue_29179_yvan_eventpulse_db
-- =====================================================================
-- BEFORE INSERT OR UPDATE OR DELETE ... (statement level, no FOR EACH ROW)
--   * statement level: fires ONCE per statement, before any row changes,
--     even when the statement touches 0 rows; a denied UPDATE of 10,000
--     rows costs one check and one audit row, not 10,000;
--   * all the logic is in prc_check_dml_window, so every table enforces
--     exactly the same rule with exactly the same message.
-- RESERVATION has the compound trigger (script 08) instead.
-- Not protected by this rule: HOLIDAYS (the administrator must be able
-- to add next month's holidays on a working day; only the owner has
-- privileges on it), AUDIT_LOG (append-only, script 09) and TEST_LOG.
-- =====================================================================

SET ECHO ON
@database/_check_pdb.sql

CREATE OR REPLACE TRIGGER trg_event_category_dml_rule
  BEFORE INSERT OR UPDATE OR DELETE ON event_category
DECLARE
  v_audit_id audit_log.audit_id%TYPE;
BEGIN
  prc_check_dml_window('EVENT_CATEGORY', CASE WHEN INSERTING THEN 'INSERT' WHEN UPDATING THEN 'UPDATE' ELSE 'DELETE' END, v_audit_id);
END;
/
CREATE OR REPLACE TRIGGER trg_event_type_dml_rule
  BEFORE INSERT OR UPDATE OR DELETE ON event_type
DECLARE
  v_audit_id audit_log.audit_id%TYPE;
BEGIN
  prc_check_dml_window('EVENT_TYPE', CASE WHEN INSERTING THEN 'INSERT' WHEN UPDATING THEN 'UPDATE' ELSE 'DELETE' END, v_audit_id);
END;
/
CREATE OR REPLACE TRIGGER trg_park_dml_rule
  BEFORE INSERT OR UPDATE OR DELETE ON park
DECLARE
  v_audit_id audit_log.audit_id%TYPE;
BEGIN
  prc_check_dml_window('PARK', CASE WHEN INSERTING THEN 'INSERT' WHEN UPDATING THEN 'UPDATE' ELSE 'DELETE' END, v_audit_id);
END;
/
CREATE OR REPLACE TRIGGER trg_facility_dml_rule
  BEFORE INSERT OR UPDATE OR DELETE ON facility
DECLARE
  v_audit_id audit_log.audit_id%TYPE;
BEGIN
  prc_check_dml_window('FACILITY', CASE WHEN INSERTING THEN 'INSERT' WHEN UPDATING THEN 'UPDATE' ELSE 'DELETE' END, v_audit_id);
END;
/
CREATE OR REPLACE TRIGGER trg_organization_dml_rule
  BEFORE INSERT OR UPDATE OR DELETE ON organization
DECLARE
  v_audit_id audit_log.audit_id%TYPE;
BEGIN
  prc_check_dml_window('ORGANIZATION', CASE WHEN INSERTING THEN 'INSERT' WHEN UPDATING THEN 'UPDATE' ELSE 'DELETE' END, v_audit_id);
END;
/
CREATE OR REPLACE TRIGGER trg_requestor_dml_rule
  BEFORE INSERT OR UPDATE OR DELETE ON requestor
DECLARE
  v_audit_id audit_log.audit_id%TYPE;
BEGIN
  prc_check_dml_window('REQUESTOR', CASE WHEN INSERTING THEN 'INSERT' WHEN UPDATING THEN 'UPDATE' ELSE 'DELETE' END, v_audit_id);
END;
/
CREATE OR REPLACE TRIGGER trg_permit_status_dml_rule
  BEFORE INSERT OR UPDATE OR DELETE ON permit_status
DECLARE
  v_audit_id audit_log.audit_id%TYPE;
BEGIN
  prc_check_dml_window('PERMIT_STATUS', CASE WHEN INSERTING THEN 'INSERT' WHEN UPDATING THEN 'UPDATE' ELSE 'DELETE' END, v_audit_id);
END;
/
CREATE OR REPLACE TRIGGER trg_pst_dml_rule
  BEFORE INSERT OR UPDATE OR DELETE ON permit_status_transition
DECLARE
  v_audit_id audit_log.audit_id%TYPE;
BEGIN
  prc_check_dml_window('PERMIT_STATUS_TRANSITION', CASE WHEN INSERTING THEN 'INSERT' WHEN UPDATING THEN 'UPDATE' ELSE 'DELETE' END, v_audit_id);
END;
/
CREATE OR REPLACE TRIGGER trg_event_dml_rule
  BEFORE INSERT OR UPDATE OR DELETE ON event
DECLARE
  v_audit_id audit_log.audit_id%TYPE;
BEGIN
  prc_check_dml_window('EVENT', CASE WHEN INSERTING THEN 'INSERT' WHEN UPDATING THEN 'UPDATE' ELSE 'DELETE' END, v_audit_id);
END;
/
SHOW ERRORS
SELECT trigger_name, table_name, trigger_type, triggering_event, status
  FROM user_triggers WHERE trigger_name LIKE 'TRG\_%' ESCAPE '\' ORDER BY table_name;
