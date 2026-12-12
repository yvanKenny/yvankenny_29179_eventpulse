-- =====================================================================
-- Student : Yvan Kenny RUHUMURIZA   | Student ID : 29179
-- Group   : Tuesday (tue)           | Project    : EventPulse
-- Phase V - Script 02 : FN_GET_FACILITY_ID  (LOOKUP function)
-- Run as  : yvan_admin in tue_29179_yvan_eventpulse_db
-- =====================================================================
-- Problem : staff and the app know a facility by its name, the tables
--           store its id. Turns a name into the id, ignoring case and
--           extra spaces (uses index idx_facility_upper_name).
-- Called  : prc_request_reservation, pkg_ep_booking, the app, SQL.
-- Errors  : empty name          -> -20008 e_invalid_input
--           unknown name        -> -20001 e_facility_not_found
--           two names match     -> -20099 (cannot happen: uq_facility_name)
-- =====================================================================

SET ECHO ON
@database/_check_pdb.sql

CREATE OR REPLACE FUNCTION fn_get_facility_id (
  p_facility_name IN facility.facility_name%TYPE
) RETURN facility.facility_id%TYPE
IS
  v_facility_id  facility.facility_id%TYPE;
BEGIN
  IF TRIM(p_facility_name) IS NULL THEN
    RAISE_APPLICATION_ERROR(pkg_ep_const.gc_err_invalid_input, 'Please give a facility name.');
  END IF;

  SELECT facility_id
    INTO v_facility_id
    FROM facility
   WHERE UPPER(facility_name) = UPPER(TRIM(p_facility_name));

  RETURN v_facility_id;
EXCEPTION
  WHEN NO_DATA_FOUND THEN                                   -- predefined exception
    RAISE_APPLICATION_ERROR(pkg_ep_const.gc_err_facility_not_found,
      'Facility "' || p_facility_name || '" does not exist. Check the spelling.');
  WHEN TOO_MANY_ROWS THEN                                   -- predefined exception
    RAISE_APPLICATION_ERROR(pkg_ep_const.gc_err_unexpected,
      'More than one facility is called "' || p_facility_name || '".');
END fn_get_facility_id;
/
SHOW ERRORS FUNCTION fn_get_facility_id
