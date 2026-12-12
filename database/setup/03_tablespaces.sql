-- =====================================================================
-- Student : Yvan Kenny RUHUMURIZA   | Student ID : 29179
-- Group   : Tuesday (tue)           | Project    : EventPulse
-- Phase III - Script 03 : data, index and temporary tablespaces
-- Run as  : SYS AS SYSDBA or yvan_admin, inside the PDB
-- =====================================================================
--   eventpulse_data  100M  AUTOEXTEND ON NEXT 10M MAXSIZE 1G    (tables)
--   eventpulse_idx    50M  AUTOEXTEND ON NEXT 10M MAXSIZE 500M  (indexes)
--   eventpulse_temp   50M  AUTOEXTEND ON NEXT 10M MAXSIZE 500M  (sorts)
-- Datafile names are left to Oracle: with Oracle Managed Files it picks
-- the path; otherwise the PDB's default folder is used (see the block).
-- =====================================================================

SET SERVEROUTPUT ON
ALTER SESSION SET CONTAINER = tue_29179_yvan_eventpulse_db;
SHOW CON_NAME

DECLARE
  v_omf  VARCHAR2(512);
  v_dir  VARCHAR2(513);
  v_file VARCHAR2(513);
  v_sep  VARCHAR2(1);

  PROCEDURE make_ts(p_name VARCHAR2, p_kind VARCHAR2, p_size VARCHAR2, p_max VARCHAR2) IS
    v_cnt  PLS_INTEGER;
    v_spec VARCHAR2(600);
  BEGIN
    SELECT COUNT(*) INTO v_cnt FROM dba_tablespaces WHERE tablespace_name = UPPER(p_name);
    IF v_cnt > 0 THEN
      DBMS_OUTPUT.PUT_LINE(UPPER(p_name) || ' already exists.');
      RETURN;
    END IF;
    v_spec := CASE WHEN v_omf IS NULL THEN ' ''' || v_dir || p_name || '01.dbf''' END;
    EXECUTE IMMEDIATE 'CREATE ' || CASE p_kind WHEN 'TEMP' THEN 'TEMPORARY TABLESPACE ' ELSE 'TABLESPACE ' END
      || p_name || CASE p_kind WHEN 'TEMP' THEN ' TEMPFILE' ELSE ' DATAFILE' END || v_spec
      || ' SIZE ' || p_size || ' AUTOEXTEND ON NEXT 10M MAXSIZE ' || p_max
      || CASE WHEN p_kind <> 'TEMP' THEN ' EXTENT MANAGEMENT LOCAL SEGMENT SPACE MANAGEMENT AUTO' END;
    DBMS_OUTPUT.PUT_LINE(UPPER(p_name) || ' created.');
  END;
BEGIN
  SELECT value INTO v_omf FROM v$parameter WHERE name = 'db_create_file_dest';
  IF v_omf IS NULL THEN
    SELECT file_name INTO v_file FROM dba_data_files WHERE tablespace_name = 'SYSTEM' AND ROWNUM = 1;
    v_sep := CASE WHEN INSTR(v_file, '/') > 0 THEN '/' ELSE '\' END;
    v_dir := SUBSTR(v_file, 1, INSTR(v_file, v_sep, -1));   -- this PDB's datafile folder
  END IF;

  make_ts('eventpulse_data', 'DATA', '100M', '1G');
  make_ts('eventpulse_idx',  'DATA', '50M',  '500M');
  make_ts('eventpulse_temp', 'TEMP', '50M',  '500M');
END;
/

-- Defaults and quotas for the admin user
ALTER USER yvan_admin DEFAULT TABLESPACE eventpulse_data TEMPORARY TABLESPACE eventpulse_temp;
ALTER USER yvan_admin QUOTA UNLIMITED ON eventpulse_data;
ALTER USER yvan_admin QUOTA UNLIMITED ON eventpulse_idx;

-- Evidence
COLUMN tablespace_name FORMAT A18
SELECT username, default_tablespace, temporary_tablespace
  FROM dba_users WHERE username = 'YVAN_ADMIN';
-- -1 = UNLIMITED
SELECT tablespace_name, max_bytes FROM dba_ts_quotas WHERE username = 'YVAN_ADMIN';
