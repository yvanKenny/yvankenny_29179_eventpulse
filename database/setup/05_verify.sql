-- =====================================================================
-- Student : Yvan Kenny RUHUMURIZA   | Student ID : 29179
-- Group   : Tuesday (tue)           | Project    : EventPulse
-- Phase III - Script 05 : EM Express port and verification queries
-- Run as  : SYS AS SYSDBA (the archive-mode query needs V$DATABASE)
-- Output  : spooled to screenshots/phase3_verify.txt
-- =====================================================================

SET LINESIZE 200 PAGESIZE 100 FEEDBACK ON
COLUMN pdb_name FORMAT A30
COLUMN tablespace_name FORMAT A18
COLUMN username FORMAT A12
SPOOL screenshots/phase3_verify.txt

ALTER SESSION SET CONTAINER = tue_29179_yvan_eventpulse_db;

-- Task 5: EM Express HTTPS port 55xx, xx = last two digits of 29179 -> 5579
-- Then open https://localhost:5579/em and log in as yvan_admin.
-- (EM Express is removed in Oracle 23ai; use SQL Developer > View > DBA instead.)
EXEC DBMS_XDB_CONFIG.SETHTTPSPORT(5579);
SELECT DBMS_XDB_CONFIG.GETHTTPSPORT AS em_https_port FROM dual;

-- 0. Who, where, when (shown on every screenshot)
SELECT SYS_CONTEXT('USERENV','CON_NAME') AS pdb_name, USER AS connected_as,
       TO_CHAR(SYSDATE,'YYYY-MM-DD HH24:MI:SS') AS run_at
  FROM dual;

-- 1. The PDB exists and is open
SELECT name AS pdb_name, open_mode, restricted,
       TO_CHAR(open_time,'YYYY-MM-DD HH24:MI') AS opened
  FROM v$pdbs WHERE name = 'TUE_29179_YVAN_EVENTPULSE_DB';

-- 2. Admin user's default and temporary tablespaces, and quotas
SELECT username, account_status, default_tablespace, temporary_tablespace
  FROM dba_users WHERE username = 'YVAN_ADMIN';
SELECT username, tablespace_name,
       DECODE(max_bytes, -1, 'UNLIMITED', TO_CHAR(max_bytes/1048576)||' MB') AS quota
  FROM dba_ts_quotas WHERE username = 'YVAN_ADMIN';

-- 3. Each tablespace: size, autoextend, increment and maximum size
SELECT tablespace_name, 'DATAFILE' AS file_type,
       ROUND(bytes/1048576)    AS size_mb, autoextensible,
       ROUND(increment_by * (SELECT value FROM v$parameter WHERE name='db_block_size')/1048576) AS next_mb,
       ROUND(maxbytes/1048576) AS max_mb
  FROM dba_data_files WHERE tablespace_name LIKE 'EVENTPULSE%'
UNION ALL
SELECT tablespace_name, 'TEMPFILE',
       ROUND(bytes/1048576), autoextensible,
       ROUND(increment_by * (SELECT value FROM v$parameter WHERE name='db_block_size')/1048576),
       ROUND(maxbytes/1048576)
  FROM dba_temp_files WHERE tablespace_name LIKE 'EVENTPULSE%'
ORDER BY 1;

-- 4. Archive log mode of the database (CDB-wide setting)
SELECT name AS cdb_name, log_mode FROM v$database;

SPOOL OFF
