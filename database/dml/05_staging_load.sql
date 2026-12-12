-- =====================================================================
-- Student : Yvan Kenny RUHUMURIZA   | Student ID : 29179
-- Group   : Tuesday (tue)           | Project    : EventPulse
-- Phase IV - Script 05 : load the raw CSV into a text-only staging table
-- Run as  : yvan_admin in tue_29179_yvan_eventpulse_db
-- =====================================================================
-- Method: external table (ORACLE_LOADER) over data/raw/, copied into
-- STG_PERMITS. Every staging column is VARCHAR2, so no row can be
-- rejected for a bad date or number; cleaning happens in 06.
-- The file must be readable by the database server. Copy
-- data\raw\chicago_park_event_permits_raw.csv (unchanged) into a plain
-- folder outside OneDrive, e.g. C:\eventpulse_data, and point raw_dir
-- there: the Oracle service account cannot read OneDrive folders, and
-- the loader writes its .bad/.log files next to the CSV, which must
-- never happen inside data\raw (raw data is never edited).
-- Alternative: SQL Developer > right-click STG_PERMITS > Import Data,
-- choose the CSV, header = yes, map the 9 columns in order.
-- =====================================================================

SET ECHO ON
@database/_check_pdb.sql

-- >>> EDIT THIS PATH: folder that holds the copied CSV (no OneDrive) <<<
DEFINE raw_dir = 'C:\eventpulse_data'

CREATE OR REPLACE DIRECTORY ep_raw_dir AS '&raw_dir';

BEGIN
  FOR t IN (SELECT table_name FROM user_tables WHERE table_name IN ('EXT_PERMITS','STG_PERMITS')) LOOP
    EXECUTE IMMEDIATE 'DROP TABLE ' || t.table_name || ' PURGE';
  END LOOP;
END;
/

-- External table: reads the CSV in place (UTF-8, header skipped).
-- The file uses CRLF line ends; a CR left over on a Linux server is removed in 06 step 1.
CREATE TABLE ext_permits (
  requestor          VARCHAR2(200),
  organization       VARCHAR2(200),
  park_number        VARCHAR2(50),
  facility_name      VARCHAR2(200),
  start_date_txt     VARCHAR2(50),
  end_date_txt       VARCHAR2(50),
  event_type         VARCHAR2(200),
  event_description  VARCHAR2(1000),
  permit_status      VARCHAR2(50)
)
ORGANIZATION EXTERNAL (
  TYPE ORACLE_LOADER
  DEFAULT DIRECTORY ep_raw_dir
  ACCESS PARAMETERS (
    RECORDS DELIMITED BY NEWLINE
    CHARACTERSET AL32UTF8
    SKIP 1
    BADFILE ep_raw_dir:'ext_permits.bad'
    LOGFILE ep_raw_dir:'ext_permits.log'
    FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
    MISSING FIELD VALUES ARE NULL
    ( requestor CHAR(200), organization CHAR(200), park_number CHAR(50), facility_name CHAR(200),
      start_date_txt CHAR(50), end_date_txt CHAR(50), event_type CHAR(200),
      event_description CHAR(1000), permit_status CHAR(50) )
  )
  LOCATION ('chicago_park_event_permits_raw.csv')
)
REJECT LIMIT UNLIMITED;

-- Staging table: all text, plus a load sequence number for traceability
CREATE TABLE stg_permits (
  stg_id             NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_stg_permits PRIMARY KEY,
  requestor          VARCHAR2(200),
  organization       VARCHAR2(200),
  park_number        VARCHAR2(50),
  facility_name      VARCHAR2(200),
  start_date_txt     VARCHAR2(50),
  end_date_txt       VARCHAR2(50),
  event_type         VARCHAR2(200),
  event_description  VARCHAR2(1000),
  permit_status      VARCHAR2(50),
  loaded_on          DATE DEFAULT SYSDATE CONSTRAINT nn_stg_permits_loaded_on NOT NULL
) TABLESPACE eventpulse_data;

INSERT /*+ APPEND */ INTO stg_permits
       (requestor, organization, park_number, facility_name, start_date_txt, end_date_txt,
        event_type, event_description, permit_status)
SELECT requestor, organization, park_number, facility_name, start_date_txt, end_date_txt,
       event_type, event_description, permit_status
  FROM ext_permits;
COMMIT;

-- Evidence: the file has 94,487 data rows; staging must hold all of them
SELECT COUNT(*) AS staged_rows, 94487 AS rows_in_file,
       CASE WHEN COUNT(*) = 94487 THEN 'OK - every raw row staged' ELSE 'CHECK ext_permits.bad/.log' END AS result
  FROM stg_permits;

COLUMN requestor FORMAT A22
COLUMN facility_name FORMAT A28
COLUMN event_description FORMAT A40
SELECT stg_id, requestor, park_number, facility_name, start_date_txt, permit_status, event_description
  FROM stg_permits
 WHERE stg_id <= 5
 ORDER BY stg_id;
