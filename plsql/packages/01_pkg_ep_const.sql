-- =====================================================================
-- Student : Yvan Kenny RUHUMURIZA   | Student ID : 29179
-- Group   : Tuesday (tue)           | Project    : EventPulse
-- Phase V - Script 01 : PKG_EP_CONST (specification only)
-- Run as  : yvan_admin in tue_29179_yvan_eventpulse_db
-- =====================================================================
-- One place for every value that might change and for every error the
-- system can raise. Code refers to pkg_ep_const.gc_..., never to a
-- literal, so a rule change (e.g. the longest booking) is one edit here.
-- A spec with no body needs no package body.
-- =====================================================================

SET ECHO ON
@database/_check_pdb.sql

CREATE OR REPLACE PACKAGE pkg_ep_const AUTHID DEFINER IS

  -- ---------- flags ----------
  gc_yes                CONSTANT CHAR(1) := 'Y';
  gc_no                 CONSTANT CHAR(1) := 'N';

  -- ---------- status codes (must exist in PERMIT_STATUS) ----------
  gc_status_tentative   CONSTANT permit_status.status_code%TYPE := 'TENTATIVE';
  gc_status_on_hold     CONSTANT permit_status.status_code%TYPE := 'ON_HOLD';
  gc_status_waiting     CONSTANT permit_status.status_code%TYPE := 'WAITING_DECISION';
  gc_status_approved    CONSTANT permit_status.status_code%TYPE := 'APPROVED';
  gc_status_completed   CONSTANT permit_status.status_code%TYPE := 'COMPLETED';
  gc_status_cancelled   CONSTANT permit_status.status_code%TYPE := 'CANCELLED';

  -- ---------- business limits ----------
  -- end_date - start_date (same as ck_reservation_start_date)
  gc_max_span_days      CONSTANT PLS_INTEGER := 366;
  -- how far prc_next_free_start looks ahead
  gc_search_limit_days  CONSTANT PLS_INTEGER := 365;
  -- rows per BULK COLLECT fetch
  gc_bulk_limit         CONSTANT PLS_INTEGER := 1000;

  -- ---------- error numbers (RAISE_APPLICATION_ERROR range -20000..-20999) ----------
  gc_err_facility_not_found  CONSTANT PLS_INTEGER := -20001;
  gc_err_invalid_dates       CONSTANT PLS_INTEGER := -20002;
  gc_err_facility_busy       CONSTANT PLS_INTEGER := -20003;
  gc_err_invalid_status      CONSTANT PLS_INTEGER := -20004;
  gc_err_bad_transition      CONSTANT PLS_INTEGER := -20005;
  gc_err_not_found           CONSTANT PLS_INTEGER := -20006;
  gc_err_duplicate           CONSTANT PLS_INTEGER := -20007;
  gc_err_invalid_input       CONSTANT PLS_INTEGER := -20008;
  gc_err_no_free_date        CONSTANT PLS_INTEGER := -20009;
  gc_err_unexpected          CONSTANT PLS_INTEGER := -20099;
  -- Phase VI: weekday / holiday rule
  gc_err_dml_denied          CONSTANT PLS_INTEGER := -20100;
  -- Phase VI: test clock used by another user
  gc_err_not_owner           CONSTANT PLS_INTEGER := -20101;

  -- ---------- user-defined exceptions, bound to the numbers above ----------
  e_facility_not_found  EXCEPTION;  PRAGMA EXCEPTION_INIT(e_facility_not_found, -20001);
  e_invalid_dates       EXCEPTION;  PRAGMA EXCEPTION_INIT(e_invalid_dates,      -20002);
  e_facility_busy       EXCEPTION;  PRAGMA EXCEPTION_INIT(e_facility_busy,      -20003);
  e_invalid_status      EXCEPTION;  PRAGMA EXCEPTION_INIT(e_invalid_status,     -20004);
  e_bad_transition      EXCEPTION;  PRAGMA EXCEPTION_INIT(e_bad_transition,     -20005);
  e_not_found           EXCEPTION;  PRAGMA EXCEPTION_INIT(e_not_found,          -20006);
  e_duplicate           EXCEPTION;  PRAGMA EXCEPTION_INIT(e_duplicate,          -20007);
  e_invalid_input       EXCEPTION;  PRAGMA EXCEPTION_INIT(e_invalid_input,      -20008);
  e_no_free_date        EXCEPTION;  PRAGMA EXCEPTION_INIT(e_no_free_date,       -20009);
  e_dml_denied          EXCEPTION;  PRAGMA EXCEPTION_INIT(e_dml_denied,         -20100);
  e_not_owner           EXCEPTION;  PRAGMA EXCEPTION_INIT(e_not_owner,          -20101);

END pkg_ep_const;
/
SHOW ERRORS PACKAGE pkg_ep_const
