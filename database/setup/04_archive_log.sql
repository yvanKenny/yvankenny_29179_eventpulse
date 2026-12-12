-- =====================================================================
-- Student : Yvan Kenny RUHUMURIZA   | Student ID : 29179
-- Group   : Tuesday (tue)           | Project    : EventPulse
-- Phase III - Script 04 : archive log mode
-- Run as  : SYS AS SYSDBA in CDB$ROOT
-- =====================================================================
-- WHY ARCHIVELOG CANNOT BE ENABLED FOR ONE PDB
--   All PDBs of a container share ONE set of online redo logs, owned by
--   the CDB. Archiving copies those shared redo logs, so it is switched
--   on or off for the whole CDB (ALTER DATABASE ARCHIVELOG in CDB$ROOT,
--   with the CDB mounted, not open). A PDB has no redo logs of its own,
--   so there is no PDB-level archive log setting.
-- =====================================================================

SET SERVEROUTPUT ON
ALTER SESSION SET CONTAINER = CDB$ROOT;

-- Part 1 (safe everywhere): show the current mode
SELECT name, log_mode FROM v$database;
ARCHIVE LOG LIST

-- Part 2: ENABLE ARCHIVELOG - ONLY ON MY OWN LOCAL INSTALLATION.
-- Never run this on the shared lab server: it restarts the whole CDB.
-- The script stops here unless you type YES.
ACCEPT go_on CHAR PROMPT 'Local installation only. Type YES to enable ARCHIVELOG (restarts the CDB): '
WHENEVER SQLERROR EXIT
BEGIN
  IF UPPER('&go_on') <> 'YES' THEN
    RAISE_APPLICATION_ERROR(-20000, 'Stopped: ARCHIVELOG mode not changed.');
  END IF;
END;
/
WHENEVER SQLERROR CONTINUE

SHUTDOWN IMMEDIATE
STARTUP MOUNT
ALTER DATABASE ARCHIVELOG;
ALTER DATABASE OPEN;
-- PDBs with a saved state reopen anyway
ALTER PLUGGABLE DATABASE ALL OPEN;

SELECT name, log_mode FROM v$database;
ARCHIVE LOG LIST
SELECT name, open_mode FROM v$pdbs ORDER BY con_id;
