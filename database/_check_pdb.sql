-- =====================================================================
-- Student : Yvan Kenny RUHUMURIZA   | Student ID : 29179
-- Group   : Tuesday (tue)           | Project    : EventPulse
-- Helper called by the Phase IV-VI scripts: stop unless we are connected
-- to the project PDB, and print who/where/when for the screenshots.
-- Connect first:
--   sqlplus yvan_admin/<your_password>@//localhost:1521/tue_29179_yvan_eventpulse_db
-- =====================================================================
WHENEVER SQLERROR EXIT SQL.SQLCODE
BEGIN
  IF SYS_CONTEXT('USERENV','CON_NAME') <> 'TUE_29179_YVAN_EVENTPULSE_DB' THEN
    RAISE_APPLICATION_ERROR(-20999, 'Connect to tue_29179_yvan_eventpulse_db first (now in '
                            || SYS_CONTEXT('USERENV','CON_NAME') || ').');
  END IF;
END;
/
WHENEVER SQLERROR CONTINUE
SELECT SYS_CONTEXT('USERENV','CON_NAME') AS pdb_name, USER AS connected_as,
       TO_CHAR(SYSDATE,'YYYY-MM-DD HH24:MI:SS') AS run_at
  FROM dual;
