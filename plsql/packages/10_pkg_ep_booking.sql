-- =====================================================================
-- Student : Yvan Kenny RUHUMURIZA   | Student ID : 29179
-- Group   : Tuesday (tue)           | Project    : EventPulse
-- Phase V - Script 10 : PKG_EP_BOOKING (specification + body)
-- Run as  : yvan_admin in tue_29179_yvan_eventpulse_db (after 01-09)
-- =====================================================================
-- Groups what the booking desk and the nightly job need:
--   PUBLIC  book_event              register an event and reserve several
--                                   facilities as ONE unit (all or nothing)
--           expire_stale_requests   nightly job: cancel requests that were
--                                   never decided before the event ended
--                                   (explicit cursor + BULK COLLECT + FORALL)
--           print_facility_calendar a facility's bookings in a period
--                                   (explicit cursor with parameters)
--   PRIVATE (body only, other users cannot call them)
--           assert_period           shared date check
--           user_message            strips "ORA-20003: " so users see text only
--           say                     one place for DBMS_OUTPUT formatting
-- The package reuses the standalone functions/procedures instead of
-- copying their logic, so each rule lives in one place.
-- =====================================================================

SET ECHO ON
@database/_check_pdb.sql

CREATE OR REPLACE PACKAGE pkg_ep_booking AUTHID DEFINER IS

  -- list of facility names for one booking
  TYPE t_facility_names IS TABLE OF facility.facility_name%TYPE;

  PROCEDURE book_event (
    p_requestor_code     IN  requestor.requestor_code%TYPE,
    p_organization_name  IN  organization.organization_name%TYPE,
    p_category_name      IN  event_category.category_name%TYPE,
    p_type_name          IN  event_type.type_name%TYPE,
    p_event_name         IN  event.event_name%TYPE,
    p_order_number       IN  event.order_number%TYPE,
    p_facilities         IN  t_facility_names,
    p_start_date         IN  reservation.start_date%TYPE,
    p_end_date           IN  reservation.end_date%TYPE,
    p_exclusive_use      IN  reservation.exclusive_use%TYPE DEFAULT pkg_ep_const.gc_yes,
    p_event_id           OUT event.event_id%TYPE,
    p_reservations_made  OUT PLS_INTEGER
  );

  PROCEDURE expire_stale_requests (
    p_as_of           IN  DATE,
    p_rows_cancelled  OUT PLS_INTEGER
  );

  PROCEDURE print_facility_calendar (
    p_facility_name  IN facility.facility_name%TYPE,
    p_from           IN DATE,
    p_to             IN DATE
  );

END pkg_ep_booking;
/
SHOW ERRORS PACKAGE pkg_ep_booking

CREATE OR REPLACE PACKAGE BODY pkg_ep_booking IS

  -- ================= private subprograms =================

  -- one place for output formatting
  PROCEDURE say (p_text IN VARCHAR2) IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE('[pkg_ep_booking] ' || p_text);
  END say;

  -- "ORA-20003: Washington ... is already booked" -> "Washington ... is already booked"
  FUNCTION user_message (p_sqlerrm IN VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    RETURN REGEXP_REPLACE(p_sqlerrm, '^ORA-[0-9]+: ', '');
  END user_message;

  -- shared period check
  PROCEDURE assert_period (p_from IN DATE, p_to IN DATE) IS
  BEGIN
    IF p_from IS NULL OR p_to IS NULL THEN
      RAISE_APPLICATION_ERROR(pkg_ep_const.gc_err_invalid_dates, 'Both dates of the period are required.');
    ELSIF TRUNC(p_to) < TRUNC(p_from) THEN
      RAISE_APPLICATION_ERROR(pkg_ep_const.gc_err_invalid_dates,
        'The period ends (' || TO_CHAR(p_to, 'YYYY-MM-DD') || ') before it starts (' || TO_CHAR(p_from, 'YYYY-MM-DD') || ').');
    END IF;
  END assert_period;

  -- ================= public subprograms =================

  PROCEDURE book_event (
    p_requestor_code     IN  requestor.requestor_code%TYPE,
    p_organization_name  IN  organization.organization_name%TYPE,
    p_category_name      IN  event_category.category_name%TYPE,
    p_type_name          IN  event_type.type_name%TYPE,
    p_event_name         IN  event.event_name%TYPE,
    p_order_number       IN  event.order_number%TYPE,
    p_facilities         IN  t_facility_names,
    p_start_date         IN  reservation.start_date%TYPE,
    p_end_date           IN  reservation.end_date%TYPE,
    p_exclusive_use      IN  reservation.exclusive_use%TYPE DEFAULT pkg_ep_const.gc_yes,
    p_event_id           OUT event.event_id%TYPE,
    p_reservations_made  OUT PLS_INTEGER
  ) IS
    v_reservation_id  reservation.reservation_id%TYPE;
    v_made            PLS_INTEGER := 0;
    v_code            PLS_INTEGER;
  BEGIN
    -- Everything below succeeds or fails together: an event with only
    -- some of its facilities would be worse than no booking at all.
    SAVEPOINT sp_book_event;

    IF p_facilities IS NULL OR p_facilities.COUNT = 0 THEN
      RAISE_APPLICATION_ERROR(pkg_ep_const.gc_err_invalid_input, 'Choose at least one facility.');
    END IF;
    assert_period(p_start_date, p_end_date);

    prc_register_event(p_requestor_code, p_organization_name, p_category_name, p_type_name,
                       p_event_name, p_order_number, p_event_id);

    FOR i IN 1 .. p_facilities.COUNT LOOP
      prc_request_reservation(p_event_id, p_facilities(i), p_start_date, p_end_date,
                              p_exclusive_use, v_reservation_id);
      v_made := v_made + 1;
      say('reserved ' || p_facilities(i) || ' as reservation ' || v_reservation_id);
    END LOOP;

    p_reservations_made := v_made;
    say('event ' || p_event_id || ' booked with ' || v_made || ' facilities (not yet committed).');

  EXCEPTION
    WHEN OTHERS THEN
      -- undo the event AND every reservation already made
      ROLLBACK TO sp_book_event;
      p_event_id := NULL;
      p_reservations_made := 0;
      -- keep our own error number (so callers can still catch e_facility_busy etc.)
      v_code := CASE WHEN SQLCODE BETWEEN -20999 AND -20000 THEN SQLCODE ELSE pkg_ep_const.gc_err_unexpected END;
      say('booking cancelled after ' || v_made || ' facilities: ' || user_message(SQLERRM));
      RAISE_APPLICATION_ERROR(v_code, 'Booking cancelled, nothing was saved. ' || user_message(SQLERRM));
  END book_event;


  PROCEDURE expire_stale_requests (
    p_as_of           IN  DATE,
    p_rows_cancelled  OUT PLS_INTEGER
  ) IS
    -- explicit cursor: every undecided request whose event is already over
    CURSOR c_stale (cp_as_of DATE) IS
      SELECT reservation_id
        FROM reservation
       WHERE status_code IN (pkg_ep_const.gc_status_tentative,
                             pkg_ep_const.gc_status_on_hold,
                             pkg_ep_const.gc_status_waiting)
         AND end_date < TRUNC(cp_as_of);

    TYPE t_ids IS TABLE OF reservation.reservation_id%TYPE;
    v_ids    t_ids;
    v_total  PLS_INTEGER := 0;
    v_rounds PLS_INTEGER := 0;
  BEGIN
    IF p_as_of IS NULL OR TRUNC(p_as_of) > TRUNC(SYSDATE) THEN
      RAISE_APPLICATION_ERROR(pkg_ep_const.gc_err_invalid_dates,
        'The cut-off date is required and may not be in the future.');
    END IF;

    SAVEPOINT sp_expire;
    OPEN c_stale(p_as_of);
    LOOP
      -- fetch up to gc_bulk_limit ids in ONE call instead of one row per call
      FETCH c_stale BULK COLLECT INTO v_ids LIMIT pkg_ep_const.gc_bulk_limit;
      EXIT WHEN v_ids.COUNT = 0;

      -- send all the updates of this batch to SQL in ONE call
      FORALL i IN 1 .. v_ids.COUNT
        UPDATE reservation
           SET status_code = pkg_ep_const.gc_status_cancelled
         WHERE reservation_id = v_ids(i)
           AND status_code IN (pkg_ep_const.gc_status_tentative,
                               pkg_ep_const.gc_status_on_hold,
                               -- skip rows changed meanwhile
                               pkg_ep_const.gc_status_waiting);

      v_total  := v_total + SQL%ROWCOUNT;
      v_rounds := v_rounds + 1;
    END LOOP;
    CLOSE c_stale;

    p_rows_cancelled := v_total;
    say(v_total || ' stale requests cancelled in ' || v_rounds || ' batches (not yet committed).');

  EXCEPTION
    WHEN pkg_ep_const.e_invalid_dates THEN
      RAISE;
    WHEN pkg_ep_const.e_dml_denied OR pkg_ep_const.e_facility_busy THEN   -- Phase VI triggers
      IF c_stale%ISOPEN THEN CLOSE c_stale; END IF;
      ROLLBACK TO sp_expire;
      p_rows_cancelled := 0;
      RAISE;
    WHEN OTHERS THEN
      IF c_stale%ISOPEN THEN CLOSE c_stale; END IF;
      -- all batches or none
      ROLLBACK TO sp_expire;
      p_rows_cancelled := 0;
      RAISE_APPLICATION_ERROR(pkg_ep_const.gc_err_unexpected,
        'Expiry job stopped, nothing was changed: ' || user_message(SQLERRM));
  END expire_stale_requests;


  PROCEDURE print_facility_calendar (
    p_facility_name  IN facility.facility_name%TYPE,
    p_from           IN DATE,
    p_to             IN DATE
  ) IS
    CURSOR c_calendar (cp_facility_id facility.facility_id%TYPE, cp_from DATE, cp_to DATE) IS
      SELECT r.start_date, r.end_date, r.status_code, r.exclusive_use, e.event_name
        FROM reservation r
        JOIN event e ON e.event_id = r.event_id
       WHERE r.facility_id = cp_facility_id
         AND r.start_date <= TRUNC(cp_to)
         AND TRUNC(cp_from) <= r.end_date
       ORDER BY r.start_date, r.reservation_id;

    v_row          c_calendar%ROWTYPE;
    v_facility_id  facility.facility_id%TYPE;
  BEGIN
    assert_period(p_from, p_to);
    v_facility_id := fn_get_facility_id(p_facility_name);

    say(p_facility_name || ' from ' || TO_CHAR(p_from, 'YYYY-MM-DD') || ' to ' || TO_CHAR(p_to, 'YYYY-MM-DD'));
    OPEN c_calendar(v_facility_id, p_from, p_to);
    LOOP
      FETCH c_calendar INTO v_row;
      EXIT WHEN c_calendar%NOTFOUND;
      say('  ' || TO_CHAR(v_row.start_date, 'YYYY-MM-DD') || ' .. ' || TO_CHAR(v_row.end_date, 'YYYY-MM-DD') ||
          '  ' || RPAD(v_row.status_code, 17) ||
          CASE v_row.exclusive_use WHEN pkg_ep_const.gc_no THEN '(shared) ' END || v_row.event_name);
    END LOOP;
    IF c_calendar%ROWCOUNT = 0 THEN
      say('  no bookings in this period');
    END IF;
    say('  bookings: ' || c_calendar%ROWCOUNT || ', booked days: ' || fn_booked_days(v_facility_id, p_from, p_to));
    CLOSE c_calendar;

  EXCEPTION
    WHEN pkg_ep_const.e_invalid_dates OR pkg_ep_const.e_facility_not_found OR pkg_ep_const.e_invalid_input THEN
      IF c_calendar%ISOPEN THEN CLOSE c_calendar; END IF;
      RAISE;
    WHEN OTHERS THEN
      IF c_calendar%ISOPEN THEN CLOSE c_calendar; END IF;
      RAISE_APPLICATION_ERROR(pkg_ep_const.gc_err_unexpected, 'Could not print the calendar: ' || user_message(SQLERRM));
  END print_facility_calendar;

END pkg_ep_booking;
/
SHOW ERRORS PACKAGE BODY pkg_ep_booking
