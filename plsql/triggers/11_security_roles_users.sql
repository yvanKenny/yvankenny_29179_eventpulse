-- =====================================================================
-- Student : Yvan Kenny RUHUMURIZA   | Student ID : 29179
-- Group   : Tuesday (tue)           | Project    : EventPulse
-- Phase VI - Script 11 : access control (roles, users, profile)
-- Run as  : yvan_admin in tue_29179_yvan_eventpulse_db (has DBA)
-- =====================================================================
-- Who can do what:
--   EP_VIEWER_ROLE   public information only: the read-only views
--                    (calendar, monthly usage, type summary). No table.
--   EP_CLERK_ROLE    viewer + EXECUTE on the booking procedures and
--                    functions + the reservation detail view. NO
--                    INSERT/UPDATE/DELETE on any table: every change goes
--                    through the procedures, so it is validated (Phase V),
--                    checked by the triggers and audited (Phase VI).
--   EP_MANAGER_ROLE  clerk + approve/deny (prc_change_status), approval
--                    rates, and READ the audit log. Cannot change it.
--   yvan_admin       schema owner (DBA): creates objects, maintains
--                    HOLIDAYS, may use the test clock. Not used by staff.
-- Not granted to anyone: pkg_ep_clock, pkg_ep_audit, prc_check_dml_window,
-- HOLIDAYS, direct table privileges.
-- Passwords are typed at run time (ACCEPT ... HIDE) and never stored in
-- the repository.
-- =====================================================================

SET ECHO ON
@database/_check_pdb.sql
-- never print the typed passwords (VERIFY would show the substituted lines)
SET VERIFY OFF

ACCEPT clerk_password   CHAR PROMPT 'Password for EP_CLERK01   : ' HIDE
ACCEPT manager_password CHAR PROMPT 'Password for EP_MANAGER01 : ' HIDE
ACCEPT viewer_password  CHAR PROMPT 'Password for EP_VIEWER01  : ' HIDE

-- ---------- clean re-run ----------
BEGIN
  FOR u IN (SELECT username FROM dba_users WHERE username IN ('EP_CLERK01','EP_MANAGER01','EP_VIEWER01')) LOOP
    EXECUTE IMMEDIATE 'DROP USER ' || DBMS_ASSERT.SIMPLE_SQL_NAME(u.username) || ' CASCADE';
  END LOOP;
  FOR r IN (SELECT role FROM dba_roles WHERE role IN ('EP_VIEWER_ROLE','EP_CLERK_ROLE','EP_MANAGER_ROLE')) LOOP
    EXECUTE IMMEDIATE 'DROP ROLE ' || DBMS_ASSERT.SIMPLE_SQL_NAME(r.role);
  END LOOP;
  FOR p IN (SELECT DISTINCT profile FROM dba_profiles WHERE profile = 'EP_STAFF_PROFILE') LOOP
    EXECUTE IMMEDIATE 'DROP PROFILE ep_staff_profile CASCADE';
  END LOOP;
END;
/

-- ---------- password rules for staff accounts ----------
CREATE PROFILE ep_staff_profile LIMIT
  FAILED_LOGIN_ATTEMPTS 5          -- locked after 5 wrong passwords
  PASSWORD_LOCK_TIME    1/24       -- for one hour
  PASSWORD_LIFE_TIME    90         -- change every 90 days
  PASSWORD_REUSE_MAX    5
  -- minutes
  IDLE_TIME             30;

-- ---------- roles ----------
CREATE ROLE ep_viewer_role;
GRANT SELECT ON vw_public_calendar        TO ep_viewer_role;
GRANT SELECT ON vw_facility_monthly_usage TO ep_viewer_role;
GRANT SELECT ON vw_event_type_summary     TO ep_viewer_role;

CREATE ROLE ep_clerk_role;
GRANT ep_viewer_role TO ep_clerk_role;
GRANT SELECT  ON vw_reservation_details      TO ep_clerk_role;
GRANT EXECUTE ON fn_get_facility_id          TO ep_clerk_role;
GRANT EXECUTE ON fn_facility_is_free         TO ep_clerk_role;
GRANT EXECUTE ON fn_booked_days              TO ep_clerk_role;
GRANT EXECUTE ON fn_is_weekday_or_holiday    TO ep_clerk_role;
GRANT EXECUTE ON fn_restriction_reason       TO ep_clerk_role;
GRANT EXECUTE ON prc_register_event          TO ep_clerk_role;
GRANT EXECUTE ON prc_request_reservation     TO ep_clerk_role;
GRANT EXECUTE ON prc_next_free_start         TO ep_clerk_role;
GRANT EXECUTE ON prc_search_facilities       TO ep_clerk_role;
GRANT EXECUTE ON pkg_ep_booking              TO ep_clerk_role;

CREATE ROLE ep_manager_role;
GRANT ep_clerk_role TO ep_manager_role;
GRANT EXECUTE ON prc_change_status           TO ep_manager_role;
GRANT EXECUTE ON fn_requestor_approval_rate  TO ep_manager_role;
-- read only
GRANT SELECT  ON audit_log                   TO ep_manager_role;

-- ---------- users (one per role, for the tests) ----------
CREATE USER ep_viewer01  IDENTIFIED BY "&viewer_password"  PROFILE ep_staff_profile DEFAULT TABLESPACE eventpulse_data QUOTA 0 ON eventpulse_data;
CREATE USER ep_clerk01   IDENTIFIED BY "&clerk_password"   PROFILE ep_staff_profile DEFAULT TABLESPACE eventpulse_data QUOTA 0 ON eventpulse_data;
CREATE USER ep_manager01 IDENTIFIED BY "&manager_password" PROFILE ep_staff_profile DEFAULT TABLESPACE eventpulse_data QUOTA 0 ON eventpulse_data;

GRANT CREATE SESSION TO ep_viewer01, ep_clerk01, ep_manager01;
GRANT ep_viewer_role  TO ep_viewer01;
GRANT ep_clerk_role   TO ep_clerk01;
GRANT ep_manager_role TO ep_manager01;

UNDEFINE clerk_password manager_password viewer_password

-- ---------- evidence ----------
COLUMN grantee FORMAT A16
COLUMN privilege FORMAT A10
COLUMN table_name FORMAT A30
SELECT grantee, privilege, table_name FROM dba_tab_privs
 WHERE grantee IN ('EP_VIEWER_ROLE','EP_CLERK_ROLE','EP_MANAGER_ROLE') ORDER BY grantee, table_name;
SELECT grantee, granted_role FROM dba_role_privs
 WHERE grantee IN ('EP_VIEWER01','EP_CLERK01','EP_MANAGER01','EP_CLERK_ROLE','EP_MANAGER_ROLE') ORDER BY grantee;
-- nobody but the owner has INSERT/UPDATE/DELETE on a project table (must return no rows)
SELECT grantee, privilege, table_name FROM dba_tab_privs
 WHERE owner = USER AND privilege IN ('INSERT','UPDATE','DELETE');
