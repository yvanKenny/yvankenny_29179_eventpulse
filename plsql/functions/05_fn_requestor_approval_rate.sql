-- =====================================================================
-- Student : Yvan Kenny RUHUMURIZA   | Student ID : 29179
-- Group   : Tuesday (tue)           | Project    : EventPulse
-- Phase V - Script 05 : FN_REQUESTOR_APPROVAL_RATE  (CALCULATION + LOOKUP)
-- Run as  : yvan_admin in tue_29179_yvan_eventpulse_db
-- =====================================================================
-- Problem : when a request arrives, the permit officer wants to know the
--           applicant's track record. Returns the percentage (0-100, one
--           decimal) of the requestor's reservations that were APPROVED
--           or COMPLETED. Returns NULL when the requestor has no
--           reservations yet (no history is not the same as 0 %).
-- Called  : the permit officer screen, reports, SQL.
-- Errors  : empty code     -> -20008 e_invalid_input
--           unknown code   -> -20006 e_not_found
-- =====================================================================

SET ECHO ON
@database/_check_pdb.sql

CREATE OR REPLACE FUNCTION fn_requestor_approval_rate (
  p_requestor_code IN requestor.requestor_code%TYPE
) RETURN NUMBER
IS
  v_requestor_id  requestor.requestor_id%TYPE;
  v_total         PLS_INTEGER;
  v_approved      PLS_INTEGER;
BEGIN
  IF TRIM(p_requestor_code) IS NULL THEN
    RAISE_APPLICATION_ERROR(pkg_ep_const.gc_err_invalid_input, 'Please give a requestor code such as REQ-00419.');
  END IF;

  SELECT requestor_id INTO v_requestor_id
    FROM requestor WHERE UPPER(requestor_code) = UPPER(TRIM(p_requestor_code));   -- 'req-00419' also works

  SELECT COUNT(*),
         COUNT(CASE WHEN r.status_code IN (pkg_ep_const.gc_status_approved, pkg_ep_const.gc_status_completed) THEN 1 END)
    INTO v_total, v_approved
    FROM reservation r
    JOIN event e ON e.event_id = r.event_id
   WHERE e.requestor_id = v_requestor_id;

  IF v_total = 0 THEN
    RETURN NULL;
  END IF;
  RETURN ROUND(100 * v_approved / v_total, 1);
EXCEPTION
  WHEN NO_DATA_FOUND THEN
    RAISE_APPLICATION_ERROR(pkg_ep_const.gc_err_not_found,
      'Requestor ' || p_requestor_code || ' is not registered.');
END fn_requestor_approval_rate;
/
SHOW ERRORS FUNCTION fn_requestor_approval_rate
