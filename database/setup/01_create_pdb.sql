-- =====================================================================
-- Student : Yvan Kenny RUHUMURIZA   | Student ID : 29179
-- Group   : Tuesday (tue)           | Project    : EventPulse
-- Course  : INSY 8311 - Database Development with PL/SQL
-- Phase III - Script 01 : create the pluggable database (PDB)
-- Run as  : SYS AS SYSDBA in the container root      sqlplus / as sysdba
-- =====================================================================
-- PDB name pattern  : GroupName_StudentID_FirstName_ProjectName_DB
--   tue_29179_yvan_eventpulse_db  -> 28 characters (limit 30),
--   lowercase letters, digits and underscores, starts with a letter.
-- PDB admin user    : yvan_admin. Its password is typed when the script
--   asks (hidden) and is never stored in the repository. DBA is granted in 02.
--
-- No path to edit: the block finds the PDB$SEED datafile folder and
-- creates the new PDB in a sibling folder named after the PDB. When
-- Oracle Managed Files is on (db_create_file_dest set) Oracle picks the
-- location itself and FILE_NAME_CONVERT is not used.
-- =====================================================================

SET SERVEROUTPUT ON
SET LINESIZE 200
SET VERIFY OFF
ACCEPT admin_password CHAR PROMPT 'Password for the PDB admin user YVAN_ADMIN: ' HIDE
ALTER SESSION SET CONTAINER = CDB$ROOT;
SHOW CON_NAME

DECLARE
  c_pdb      CONSTANT VARCHAR2(30) := 'tue_29179_yvan_eventpulse_db';
  v_omf      VARCHAR2(512);
  v_seedfile VARCHAR2(513);
  v_sep      VARCHAR2(1);
  v_seed_dir VARCHAR2(513);
  v_parent   VARCHAR2(513);
  v_sql      VARCHAR2(2000);
  v_exists   PLS_INTEGER;
BEGIN
  SELECT COUNT(*) INTO v_exists FROM v$pdbs WHERE name = UPPER(c_pdb);
  IF v_exists > 0 THEN
    DBMS_OUTPUT.PUT_LINE('PDB ' || UPPER(c_pdb) || ' already exists - nothing created.');
    RETURN;
  END IF;

  SELECT value INTO v_omf FROM v$parameter WHERE name = 'db_create_file_dest';

  v_sql := 'CREATE PLUGGABLE DATABASE ' || c_pdb ||
           ' ADMIN USER yvan_admin IDENTIFIED BY "&admin_password"';

  IF v_omf IS NULL THEN
    -- PDB$SEED
    SELECT name INTO v_seedfile FROM v$datafile WHERE con_id = 2 AND ROWNUM = 1;
    v_sep      := CASE WHEN INSTR(v_seedfile, '/') > 0 THEN '/' ELSE '\' END;
    v_seed_dir := SUBSTR(v_seedfile, 1, INSTR(v_seedfile, v_sep, -1));
    v_parent   := SUBSTR(v_seed_dir, 1, INSTR(v_seed_dir, v_sep, -1, 2));
    v_sql := v_sql || ' FILE_NAME_CONVERT = (''' || v_seed_dir || ''', '''
                   || v_parent || c_pdb || v_sep || ''')';
  END IF;

  -- never print the password
  DBMS_OUTPUT.PUT_LINE('Running: ' || REPLACE(v_sql, '"&admin_password"', '"********"'));
  EXECUTE IMMEDIATE v_sql;
  EXECUTE IMMEDIATE 'ALTER PLUGGABLE DATABASE ' || c_pdb || ' OPEN';
  -- SAVE STATE: the PDB reopens automatically after the CDB restarts
  EXECUTE IMMEDIATE 'ALTER PLUGGABLE DATABASE ' || c_pdb || ' SAVE STATE';
  DBMS_OUTPUT.PUT_LINE('PDB ' || UPPER(c_pdb) || ' created, opened and state saved.');
END;
/
UNDEFINE admin_password

-- Evidence
COLUMN name FORMAT A32
SELECT con_id, name, open_mode, restricted FROM v$pdbs ORDER BY con_id;
SELECT con_name, instance_name, state FROM dba_pdb_saved_states;
