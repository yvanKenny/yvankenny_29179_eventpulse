-- =====================================================================
-- Student : Yvan Kenny RUHUMURIZA   | Student ID : 29179
-- Group   : Tuesday (tue)           | Project    : EventPulse
-- Phase V - create every PL/SQL object in the order it must be run
-- Run from the repository folder:
--   sqlplus yvan_admin/<your_password>@//localhost:1521/tue_29179_yvan_eventpulse_db
--   SQL> @plsql/run_all.sql
-- =====================================================================
SET SERVEROUTPUT ON
@plsql/00_setup_status_transition.sql
@plsql/packages/01_pkg_ep_const.sql
@plsql/functions/02_fn_get_facility_id.sql
@plsql/functions/03_fn_facility_is_free.sql
@plsql/functions/04_fn_booked_days.sql
@plsql/functions/05_fn_requestor_approval_rate.sql
@plsql/procedures/06_prc_register_event.sql
@plsql/procedures/07_prc_request_reservation.sql
@plsql/procedures/08_prc_change_status.sql
@plsql/procedures/09_prc_next_free_start.sql
@plsql/packages/10_pkg_ep_booking.sql
@plsql/99_compile_check.sql
