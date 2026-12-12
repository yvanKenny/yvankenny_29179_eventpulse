-- =====================================================================
-- Student : Yvan Kenny RUHUMURIZA   | Student ID : 29179
-- Group   : Tuesday (tue)           | Project    : EventPulse
-- Phase IV - Script 06 : clean the staged data
-- Run as  : yvan_admin in tue_29179_yvan_eventpulse_db (after 05)
-- =====================================================================
-- STG_PERMITS stays exactly as loaded (for row-count comparison).
-- STG_CLEAN is a working copy with extra typed columns; every step
-- below follows the cleaning checklist in docs/design/normalization.md
-- and writes the number of rows it changed to CLEAN_LOG.
-- "Expected" = count obtained when the same rules were replayed on the
-- raw file before loading (see the Phase IV notes in the README).
-- =====================================================================

SET ECHO ON
SET SERVEROUTPUT ON
@database/_check_pdb.sql

BEGIN
  FOR t IN (SELECT table_name FROM user_tables WHERE table_name IN ('STG_CLEAN','CLEAN_LOG')) LOOP
    EXECUTE IMMEDIATE 'DROP TABLE ' || t.table_name || ' PURGE';
  END LOOP;
END;
/

CREATE TABLE clean_log (
  step_no        NUMBER(3)     CONSTRAINT pk_clean_log PRIMARY KEY,
  step_name      VARCHAR2(120) CONSTRAINT nn_clean_log_step_name NOT NULL,
  rows_affected  NUMBER        CONSTRAINT nn_clean_log_rows NOT NULL,
  expected_rows  NUMBER,
  logged_at      TIMESTAMP     DEFAULT SYSTIMESTAMP CONSTRAINT nn_clean_log_logged_at NOT NULL
) TABLESPACE eventpulse_data;

-- Working copy: raw text columns + cleaned/typed target columns
CREATE TABLE stg_clean TABLESPACE eventpulse_data AS
SELECT stg_id, requestor, organization, park_number, facility_name, start_date_txt, end_date_txt,
       event_type, event_description, permit_status,
       CAST(NULL AS VARCHAR2(30))  AS req_code,
       CAST(NULL AS VARCHAR2(100)) AS org_name,
       CAST(NULL AS NUMBER(5))     AS park_id,
       CAST(NULL AS DATE)          AS start_date,
       CAST(NULL AS DATE)          AS end_date,
       CAST(NULL AS VARCHAR2(40))  AS category_name,
       CAST(NULL AS VARCHAR2(60))  AS type_name,
       CAST(NULL AS VARCHAR2(200)) AS event_name,
       CAST(NULL AS NUMBER(8))     AS order_number,
       CAST(NULL AS CHAR(1))       AS exclusive_use,
       CAST(NULL AS VARCHAR2(20))  AS status_code
  FROM stg_permits;

DECLARE
  PROCEDURE log_step(p_no NUMBER, p_name VARCHAR2, p_rows NUMBER, p_expected NUMBER) IS
  BEGIN
    INSERT INTO clean_log (step_no, step_name, rows_affected, expected_rows)
    VALUES (p_no, p_name, p_rows, p_expected);
    DBMS_OUTPUT.PUT_LINE(RPAD(p_no || '. ' || p_name, 72) || LPAD(p_rows, 8) ||
                         CASE WHEN p_expected IS NOT NULL AND p_rows <> p_expected
                              THEN '   (expected ' || p_expected || ')' END);
  END;
BEGIN
  -- 1. Trim spaces (and a trailing CR left by a Linux server) from every text field
  UPDATE stg_clean
     SET requestor         = TRIM(REPLACE(requestor, CHR(13))),
         organization      = TRIM(REPLACE(organization, CHR(13))),
         park_number       = TRIM(REPLACE(park_number, CHR(13))),
         facility_name     = TRIM(REPLACE(facility_name, CHR(13))),
         start_date_txt    = TRIM(REPLACE(start_date_txt, CHR(13))),
         end_date_txt      = TRIM(REPLACE(end_date_txt, CHR(13))),
         event_type        = TRIM(REPLACE(event_type, CHR(13))),
         event_description = TRIM(REPLACE(event_description, CHR(13))),
         permit_status     = TRIM(REPLACE(permit_status, CHR(13)))
   WHERE requestor <> TRIM(REPLACE(requestor, CHR(13)))
      OR organization <> TRIM(REPLACE(organization, CHR(13)))
      OR park_number <> TRIM(REPLACE(park_number, CHR(13)))
      OR facility_name <> TRIM(REPLACE(facility_name, CHR(13)))
      OR start_date_txt <> TRIM(REPLACE(start_date_txt, CHR(13)))
      OR end_date_txt <> TRIM(REPLACE(end_date_txt, CHR(13)))
      OR event_type <> TRIM(REPLACE(event_type, CHR(13)))
      OR event_description <> TRIM(REPLACE(event_description, CHR(13)))
      OR permit_status <> TRIM(REPLACE(permit_status, CHR(13)));
  log_step(1, 'Trim spaces from text fields', SQL%ROWCOUNT, 0);

  -- 2. Remove exact duplicate rows (all 9 raw columns equal): keep the first loaded
  DELETE FROM stg_clean
   WHERE stg_id NOT IN (SELECT MIN(stg_id) FROM stg_clean
                         GROUP BY requestor, organization, park_number, facility_name, start_date_txt,
                                  end_date_txt, event_type, event_description, permit_status);
  log_step(2, 'Delete exact duplicate rows', SQL%ROWCOUNT, 7060);

  -- copy raw text into the target columns (not a cleaning step: no value changes)
  UPDATE stg_clean SET req_code = requestor, org_name = organization;

  -- 3. Organization placeholder '--' means "no organization"
  UPDATE stg_clean SET org_name = NULL WHERE organization = '--';
  log_step(3, 'Organization ''--'' -> NULL', SQL%ROWCOUNT, 83342);

  -- 4. Requestor placeholder '--' becomes the system requestor UNKNOWN
  UPDATE stg_clean SET req_code = 'UNKNOWN' WHERE requestor = '--';
  log_step(4, 'Requestor ''--'' -> UNKNOWN', SQL%ROWCOUNT, 2);

  -- 5. Merge organization spelling variants
  UPDATE stg_clean
     SET org_name = CASE org_name WHEN 'Event 360 Inc.,' THEN 'Event 360 Inc'
                                  WHEN 'Nike, Inc'       THEN 'Nike Inc' END
   WHERE org_name IN ('Event 360 Inc.,', 'Nike, Inc');
  log_step(5, 'Merge organization spelling variants', SQL%ROWCOUNT, 3);

  -- 6. Park number: text -> NUMBER (empty stays NULL: ALL LAKEFRONT)
  UPDATE stg_clean SET park_id = TO_NUMBER(park_number) WHERE park_number IS NOT NULL;
  log_step(6, 'Park number text -> NUMBER', SQL%ROWCOUNT, 87377);

  -- 7. Dates: '2019-06-01T00:00:00.000' -> DATE '2019-06-01'
  UPDATE stg_clean
     SET start_date = TO_DATE(SUBSTR(start_date_txt, 1, 10), 'YYYY-MM-DD'),
         end_date   = TO_DATE(SUBSTR(end_date_txt, 1, 10), 'YYYY-MM-DD');
  log_step(7, 'Start/end date text -> DATE', SQL%ROWCOUNT, 87427);

  -- 8. Split Event Type at the first ' - ' into category and type
  UPDATE stg_clean
     SET category_name = SUBSTR(event_type, 1, INSTR(event_type, ' - ') - 1),
         type_name     = SUBSTR(event_type, INSTR(event_type, ' - ') + 3)
   WHERE INSTR(event_type, ' - ') > 0;
  log_step(8, 'Split Event Type into category + type', SQL%ROWCOUNT, 87427);

  -- 9. Extract the permit order number '#nnnnn' from the description
  UPDATE stg_clean
     SET order_number = TO_NUMBER(REGEXP_SUBSTR(event_description, '#([0-9]+)', 1, 1, NULL, 1))
   WHERE REGEXP_LIKE(event_description, '#[0-9]+');
  log_step(9, 'Extract order number from description', SQL%ROWCOUNT, 48779);

  -- 10. Extract the usage flag '(Non-exclusive Use)'
  UPDATE stg_clean
     SET exclusive_use = CASE WHEN INSTR(event_description, '(Non-exclusive Use)') > 0 THEN 'N' ELSE 'Y' END;
  -- count only
  UPDATE stg_clean SET exclusive_use = exclusive_use WHERE exclusive_use = 'N';
  log_step(10, 'Flag non-exclusive use (exclusive_use = N)', SQL%ROWCOUNT, 33934);

  -- 11. Event name = description without number and flag, spaces squeezed
  UPDATE stg_clean
     SET event_name = TRIM(REGEXP_REPLACE(
                        REPLACE(REGEXP_REPLACE(event_description, '#[0-9]+'), '(Non-exclusive Use)'),
                        '[[:space:]]+', ' '));
  UPDATE stg_clean SET event_name = 'Unnamed event' WHERE event_name IS NULL;
  log_step(11, 'Empty event name -> ''Unnamed event''', SQL%ROWCOUNT, 13);

  -- 12. Status label -> code ('Waiting Decision' -> 'WAITING_DECISION')
  UPDATE stg_clean SET status_code = UPPER(REPLACE(permit_status, ' ', '_'));
  log_step(12, 'Status label -> status code', SQL%ROWCOUNT, 87427);

  -- 13. Same event + facility + start day loaded twice (variants merged above,
  --     or two different end dates): keep the latest end date, then the first loaded
  DELETE FROM stg_clean
   WHERE stg_id IN (
         SELECT stg_id FROM (
           SELECT stg_id,
                  ROW_NUMBER() OVER (PARTITION BY req_code, org_name, category_name, type_name, event_name,
                                                  order_number, facility_name, start_date
                                     ORDER BY end_date DESC, stg_id) AS rn
             FROM stg_clean)
          WHERE rn > 1);
  log_step(13, 'Delete duplicate reservations (keep latest end date)', SQL%ROWCOUNT, 42);

  COMMIT;
END;
/

-- Evidence: the cleaning log and what is left
COLUMN step_name FORMAT A55
SELECT step_no, step_name, rows_affected, expected_rows,
       CASE WHEN expected_rows IS NULL OR rows_affected = expected_rows THEN 'OK' ELSE 'DIFFERENT' END AS check_result
  FROM clean_log ORDER BY step_no;

SELECT (SELECT COUNT(*) FROM stg_permits) AS staged_rows,
       (SELECT COUNT(*) FROM stg_clean)   AS clean_rows,
       87385                              AS expected_clean_rows
  FROM dual;

-- No value failed a conversion
SELECT COUNT(CASE WHEN start_date IS NULL OR end_date IS NULL THEN 1 END)        AS missing_dates,
       COUNT(CASE WHEN category_name IS NULL OR type_name IS NULL THEN 1 END)    AS unsplit_types,
       COUNT(CASE WHEN park_number IS NOT NULL AND park_id IS NULL THEN 1 END)   AS bad_park_numbers,
       COUNT(CASE WHEN end_date < start_date THEN 1 END)                         AS end_before_start
  FROM stg_clean;
