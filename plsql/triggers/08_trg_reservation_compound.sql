-- =====================================================================
-- Student : Yvan Kenny RUHUMURIZA   | Student ID : 29179
-- Group   : Tuesday (tue)           | Project    : EventPulse
-- Phase VI - Script 08 : TRG_RESERVATION_COMPOUND (compound trigger)
-- Run as  : yvan_admin in tue_29179_yvan_eventpulse_db
-- =====================================================================
-- RESERVATION is the busiest table (87,385 rows; the nightly job updates
-- thousands at once) and the one where double booking happens. It needs
-- three things that no single simple trigger can do together:
--
--  BEFORE STATEMENT  apply the weekday/holiday rule ONCE (audit row,
--                    -20100 if denied); load which statuses occupy a
--                    facility, once.
--  AFTER EACH ROW    count the rows and remember the ids of rows that
--                    now hold a facility (new booking, new dates/facility,
--                    or a status that starts occupying again).
--  AFTER STATEMENT   check those rows for double booking and write the
--                    row count into the same audit row.
--
-- Why not simple triggers only?
--  * A row-level trigger may NOT query RESERVATION while RESERVATION is
--    being changed: ORA-04091 "table is mutating". The double-booking
--    check needs exactly that query. In AFTER STATEMENT the table is
--    stable and the query is allowed.
--  * The ids found in the row section must reach the statement section.
--    With separate simple triggers that needs a package variable that
--    must be reset by hand (and stays dirty if a statement fails). In a
--    compound trigger the variables live for one statement and are
--    reset automatically.
--  * One INSERT ... SELECT that books the same grove twice in the same
--    statement is caught: both new rows are visible in AFTER STATEMENT.
-- =====================================================================

SET ECHO ON
@database/_check_pdb.sql

CREATE OR REPLACE TRIGGER trg_reservation_compound
  FOR INSERT OR UPDATE OR DELETE ON reservation
  COMPOUND TRIGGER

  TYPE t_ids      IS TABLE OF reservation.reservation_id%TYPE INDEX BY PLS_INTEGER;
  TYPE t_occupies IS TABLE OF permit_status.occupies_facility%TYPE INDEX BY VARCHAR2(20);

  g_operation  audit_log.operation%TYPE;
  g_audit_id   audit_log.audit_id%TYPE;
  g_rows       PLS_INTEGER := 0;
  g_check_ids  t_ids;
  g_occupies   t_occupies;

  -- does a status keep the facility busy? (unknown status: the FK will refuse it)
  FUNCTION occupies (p_status IN VARCHAR2) RETURN BOOLEAN IS
  BEGIN
    RETURN p_status IS NOT NULL AND g_occupies.EXISTS(p_status) AND g_occupies(p_status) = pkg_ep_const.gc_yes;
  END occupies;

  BEFORE STATEMENT IS
  BEGIN
    g_operation := CASE WHEN INSERTING THEN 'INSERT' WHEN UPDATING THEN 'UPDATE' ELSE 'DELETE' END;
    -- raises -20100 when denied
    prc_check_dml_window('RESERVATION', g_operation, g_audit_id);
    FOR s IN (SELECT status_code, occupies_facility FROM permit_status) LOOP
      g_occupies(s.status_code) := s.occupies_facility;
    END LOOP;
  END BEFORE STATEMENT;

  AFTER EACH ROW IS
  BEGIN
    g_rows := g_rows + 1;
    IF INSERTING THEN
      IF occupies(:NEW.status_code) THEN
        g_check_ids(g_check_ids.COUNT + 1) := :NEW.reservation_id;
      END IF;
    ELSIF UPDATING THEN
      IF occupies(:NEW.status_code)
         AND (   :NEW.facility_id   <> :OLD.facility_id
              OR :NEW.start_date    <> :OLD.start_date
              OR :NEW.end_date      <> :OLD.end_date
              OR :NEW.exclusive_use <> :OLD.exclusive_use
              OR NOT occupies(:OLD.status_code)) THEN
        g_check_ids(g_check_ids.COUNT + 1) := :NEW.reservation_id;
      END IF;
    END IF;
  END AFTER EACH ROW;

  AFTER STATEMENT IS
    v_res     reservation%ROWTYPE;
    v_reason  VARCHAR2(400);
  BEGIN
    FOR i IN 1 .. g_check_ids.COUNT LOOP
      SELECT * INTO v_res FROM reservation WHERE reservation_id = g_check_ids(i);
      IF fn_facility_is_free(v_res.facility_id, v_res.start_date, v_res.end_date,
                             v_res.exclusive_use, v_res.reservation_id) = pkg_ep_const.gc_no THEN
        v_reason := 'double booking: facility ' || v_res.facility_id || ' is already taken between ' ||
                    TO_CHAR(v_res.start_date, 'YYYY-MM-DD') || ' and ' || TO_CHAR(v_res.end_date, 'YYYY-MM-DD');
        pkg_ep_audit.close_attempt(g_audit_id, g_rows, 'DENIED', v_reason);
        RAISE_APPLICATION_ERROR(pkg_ep_const.gc_err_facility_busy,
          g_operation || ' on RESERVATION refused: ' || v_reason || '.');
      END IF;
    END LOOP;
    pkg_ep_audit.close_attempt(g_audit_id, g_rows);
  END AFTER STATEMENT;

END trg_reservation_compound;
/
SHOW ERRORS TRIGGER trg_reservation_compound
