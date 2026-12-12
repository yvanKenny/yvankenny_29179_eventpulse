-- =====================================================================
-- Student : Yvan Kenny RUHUMURIZA   | Student ID : 29179
-- Group   : Tuesday (tue)           | Project    : EventPulse
-- Phase III - Script 02 : PDB admin user yvan_admin with the DBA role
-- Run as  : SYS AS SYSDBA (after 01_create_pdb.sql)
-- =====================================================================
-- 01 created yvan_admin as the PDB's ADMIN USER (it only holds PDB_DBA).
-- Here we grant the full DBA role inside the PDB. If the user is missing
-- (for example the PDB was cloned), it is created first.
-- The password is asked for (hidden) and used only if the user has to be
-- created here; it is never stored in the repository.
-- =====================================================================

SET SERVEROUTPUT ON
SET VERIFY OFF
ACCEPT admin_password CHAR PROMPT 'Password for YVAN_ADMIN (used only if the user is missing): ' HIDE
ALTER SESSION SET CONTAINER = tue_29179_yvan_eventpulse_db;
SHOW CON_NAME

DECLARE
  v_cnt PLS_INTEGER;
BEGIN
  SELECT COUNT(*) INTO v_cnt FROM dba_users WHERE username = 'YVAN_ADMIN';
  IF v_cnt = 0 THEN
    EXECUTE IMMEDIATE 'CREATE USER yvan_admin IDENTIFIED BY "&admin_password"';
    DBMS_OUTPUT.PUT_LINE('User YVAN_ADMIN created.');
  ELSE
    DBMS_OUTPUT.PUT_LINE('User YVAN_ADMIN already exists (PDB admin user).');
  END IF;
END;
/
UNDEFINE admin_password

GRANT CREATE SESSION TO yvan_admin;
GRANT DBA TO yvan_admin;

-- Evidence: roles granted to the admin user inside this PDB
COLUMN grantee FORMAT A15
COLUMN granted_role FORMAT A20
SELECT grantee, granted_role, admin_option
  FROM dba_role_privs
 WHERE grantee = 'YVAN_ADMIN'
 ORDER BY granted_role;

-- Next: connect as the admin user and take the screenshot
--   CONNECT yvan_admin/<your_password>@//localhost:1521/tue_29179_yvan_eventpulse_db
--   SELECT SYS_CONTEXT('USERENV','CON_NAME') pdb, USER, SYSTIMESTAMP FROM dual;
