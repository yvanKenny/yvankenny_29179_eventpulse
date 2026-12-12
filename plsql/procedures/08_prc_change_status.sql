-- =====================================================================
-- Student : Yvan Kenny RUHUMURIZA   | Student ID : 29179
-- Group   : Tuesday (tue)           | Project    : EventPulse
-- Phase V - Script 08 : PRC_CHANGE_STATUS
-- Run as  : yvan_admin in tue_29179_yvan_eventpulse_db
-- =====================================================================
-- Task    : "Approve / deny request" in the Phase I process: move a
--           reservation to a new status, only along an allowed path
--           (table PERMIT_STATUS_TRANSITION).
-- Params  : IN  p_reservation_id, p_new_status
--           OUT p_old_status   - the status before the change, so the
--                                screen can say "TENTATIVE -> APPROVED"
-- Rules   : the change must be listed in PERMIT_STATUS_TRANSITION;
--           a change into a status that occupies the facility (e.g.
--           STAGE_DENIED -> TENTATIVE, or -> APPROVED) re-checks that
--           the facility is still free, ignoring this reservation itself.
-- Concurrency: the reservation row is locked (FOR UPDATE) so two officers
--           cannot change the same reservation at the same time.
-- Transaction: SAVEPOINT + ROLLBACK TO on error; no COMMIT.
-- Errors  : -20004 unknown status   -20006 unknown reservation
--           -20005 change not allowed   -20003 facility no longer free
--           -20099 unexpected
-- =====================================================================

SET ECHO ON
@database/_check_pdb.sql

CREATE OR REPLACE PROCEDURE prc_change_status (
  p_reservation_id  IN  reservation.reservation_id%TYPE,
  p_new_status      IN  reservation.status_code%TYPE,
  p_old_status      OUT reservation.status_code%TYPE
)
IS
  v_new_status     permit_status.status_code%TYPE := UPPER(TRIM(p_new_status));
  v_new_occupies   permit_status.occupies_facility%TYPE;
  v_old_occupies   permit_status.occupies_facility%TYPE;
  -- whole row: survives new columns
  v_res            reservation%ROWTYPE;
  v_allowed        PLS_INTEGER;
  v_allowed_list   VARCHAR2(400);
BEGIN
  SAVEPOINT sp_change_status;

  -- 1. the new status must exist
  BEGIN
    SELECT occupies_facility INTO v_new_occupies FROM permit_status WHERE status_code = v_new_status;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(pkg_ep_const.gc_err_invalid_status,
        'Status "' || NVL(p_new_status, '(empty)') || '" does not exist.');
  END;

  -- 2. the reservation must exist; lock it
  BEGIN
    SELECT * INTO v_res FROM reservation WHERE reservation_id = p_reservation_id FOR UPDATE;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(pkg_ep_const.gc_err_not_found,
        'Reservation ' || NVL(TO_CHAR(p_reservation_id), '(empty)') || ' does not exist.');
  END;
  p_old_status := v_res.status_code;

  -- 3. is this change allowed?
  SELECT COUNT(*) INTO v_allowed
    FROM permit_status_transition
   WHERE from_status = v_res.status_code AND to_status = v_new_status;

  IF v_allowed = 0 THEN
    SELECT NVL(LISTAGG(to_status, ', ') WITHIN GROUP (ORDER BY to_status), 'nothing (final status)')
      INTO v_allowed_list
      FROM permit_status_transition WHERE from_status = v_res.status_code;
    RAISE_APPLICATION_ERROR(pkg_ep_const.gc_err_bad_transition,
      'A ' || v_res.status_code || ' reservation cannot become ' || v_new_status ||
      '. Allowed: ' || v_allowed_list || '.');
  END IF;

  -- 4. re-check the facility when the reservation starts occupying it again,
  --    and on approval (the final word on the venue)
  SELECT occupies_facility INTO v_old_occupies FROM permit_status WHERE status_code = v_res.status_code;
  IF (v_new_occupies = pkg_ep_const.gc_yes AND v_old_occupies = pkg_ep_const.gc_no)
     OR v_new_status = pkg_ep_const.gc_status_approved THEN
    IF fn_facility_is_free(v_res.facility_id, v_res.start_date, v_res.end_date,
                           v_res.exclusive_use, v_res.reservation_id) = pkg_ep_const.gc_no THEN
      RAISE_APPLICATION_ERROR(pkg_ep_const.gc_err_facility_busy,
        'Reservation ' || p_reservation_id || ' cannot become ' || v_new_status ||
        ': another booking now holds the facility on those dates.');
    END IF;
  END IF;

  -- 5. change it
  UPDATE reservation SET status_code = v_new_status WHERE reservation_id = p_reservation_id;

EXCEPTION
  WHEN pkg_ep_const.e_invalid_status OR pkg_ep_const.e_not_found
    OR pkg_ep_const.e_bad_transition OR pkg_ep_const.e_facility_busy OR pkg_ep_const.e_dml_denied THEN
    ROLLBACK TO sp_change_status;
    -- nothing changed
    p_old_status := NULL;
    RAISE;
  WHEN OTHERS THEN
    ROLLBACK TO sp_change_status;
    p_old_status := NULL;
    RAISE_APPLICATION_ERROR(pkg_ep_const.gc_err_unexpected, 'Could not change the status: ' || SQLERRM);
END prc_change_status;
/
SHOW ERRORS PROCEDURE prc_change_status
