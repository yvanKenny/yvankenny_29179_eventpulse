-- =====================================================================
-- Student : Yvan Kenny RUHUMURIZA   | Student ID : 29179
-- Group   : Tuesday (tue)           | Project    : EventPulse
-- Phase V - Script 06 : PRC_REGISTER_EVENT
-- Run as  : yvan_admin in tue_29179_yvan_eventpulse_db
-- =====================================================================
-- Task    : "Submit permit request" in the Phase I process: record a new
--           event for an applicant. Creates the organization on first use.
-- Params  : IN  requestor code, organization (optional), category, type,
--               event name, order number (optional)
--           OUT p_event_id   - the id Oracle generated, for the next step
-- Changes : ORGANIZATION (maybe 1 row), EVENT (1 row).
-- Transaction: SAVEPOINT at the start; on any error everything this call
--           did is undone (ROLLBACK TO) and the error is passed on.
--           No COMMIT: the caller decides (see plsql/README.md, Q5).
-- Errors  : -20008 empty/invalid input   -20006 unknown requestor or type
--           -20007 event already registered (from DUP_VAL_ON_INDEX)
--           -20099 anything unexpected, with the Oracle message
-- =====================================================================

SET ECHO ON
@database/_check_pdb.sql

CREATE OR REPLACE PROCEDURE prc_register_event (
  p_requestor_code     IN  requestor.requestor_code%TYPE,
  p_organization_name  IN  organization.organization_name%TYPE,
  p_category_name      IN  event_category.category_name%TYPE,
  p_type_name          IN  event_type.type_name%TYPE,
  p_event_name         IN  event.event_name%TYPE,
  p_order_number       IN  event.order_number%TYPE,
  p_event_id           OUT event.event_id%TYPE
)
IS
  v_requestor_id     requestor.requestor_id%TYPE;
  v_organization_id  organization.organization_id%TYPE;
  v_event_type_id    event_type.event_type_id%TYPE;
BEGIN
  SAVEPOINT sp_register_event;

  -- 1. validate the input
  IF TRIM(p_event_name) IS NULL THEN
    RAISE_APPLICATION_ERROR(pkg_ep_const.gc_err_invalid_input, 'The event needs a name.');
  END IF;
  IF p_order_number IS NOT NULL AND p_order_number <= 0 THEN
    RAISE_APPLICATION_ERROR(pkg_ep_const.gc_err_invalid_input,
      'Order number ' || p_order_number || ' is not valid: it must be a positive number.');
  END IF;

  -- 2. look up the applicant
  BEGIN
    SELECT requestor_id INTO v_requestor_id
      FROM requestor WHERE UPPER(requestor_code) = UPPER(TRIM(p_requestor_code));
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(pkg_ep_const.gc_err_not_found,
        'Requestor ' || NVL(p_requestor_code, '(empty)') || ' is not registered.');
  END;

  -- 3. look up the permit type inside its category
  BEGIN
    SELECT t.event_type_id INTO v_event_type_id
      FROM event_type t JOIN event_category c ON c.category_id = t.category_id
     WHERE UPPER(c.category_name) = UPPER(TRIM(p_category_name))
       AND UPPER(t.type_name)     = UPPER(TRIM(p_type_name));
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(pkg_ep_const.gc_err_not_found,
        'Permit type "' || p_category_name || ' - ' || p_type_name || '" does not exist.');
  END;

  -- 4. find the organization, or create it the first time it is used
  IF TRIM(p_organization_name) IS NOT NULL THEN
    BEGIN
      SELECT organization_id INTO v_organization_id
        FROM organization WHERE UPPER(organization_name) = UPPER(TRIM(p_organization_name));
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        INSERT INTO organization (organization_name)
        VALUES (TRIM(p_organization_name))
        RETURNING organization_id INTO v_organization_id;
    END;
  END IF;

  -- 5. the event itself
  INSERT INTO event (requestor_id, organization_id, event_type_id, event_name, order_number)
  VALUES (v_requestor_id, v_organization_id, v_event_type_id,
          TRIM(REGEXP_REPLACE(p_event_name, '[[:space:]]+', ' ')), p_order_number)
  RETURNING event_id INTO p_event_id;

EXCEPTION
  WHEN pkg_ep_const.e_invalid_input OR pkg_ep_const.e_not_found OR pkg_ep_const.e_dml_denied THEN
    ROLLBACK TO sp_register_event;
    -- already a clear message
    RAISE;
  WHEN DUP_VAL_ON_INDEX THEN                   -- predefined: uq_event_natural_key
    ROLLBACK TO sp_register_event;
    RAISE_APPLICATION_ERROR(pkg_ep_const.gc_err_duplicate,
      'This event is already registered for ' || p_requestor_code ||
      ' (same organization, type, name and order number).');
  WHEN OTHERS THEN
    ROLLBACK TO sp_register_event;
    RAISE_APPLICATION_ERROR(pkg_ep_const.gc_err_unexpected,
      'Could not register the event: ' || SQLERRM);
END prc_register_event;
/
SHOW ERRORS PROCEDURE prc_register_event
