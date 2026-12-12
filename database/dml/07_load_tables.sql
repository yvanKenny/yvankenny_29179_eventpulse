-- =====================================================================
-- Student : Yvan Kenny RUHUMURIZA   | Student ID : 29179
-- Group   : Tuesday (tue)           | Project    : EventPulse
-- Phase IV - Script 07 : move the cleaned data into the 9 tables
-- Run as  : yvan_admin in tue_29179_yvan_eventpulse_db (after 06)
-- =====================================================================
-- Order: parents first (category, type, park, facility, organization,
-- requestor, status), then EVENT, then RESERVATION, so every foreign
-- key finds its parent. Constraints stay ENABLED and VALIDATED during
-- the load; any bad row would stop the script instead of slipping in.
-- One transaction: if any insert fails, ROLLBACK leaves the tables empty.
-- =====================================================================

SET ECHO ON
SET SERVEROUTPUT ON
@database/_check_pdb.sql
WHENEVER SQLERROR EXIT ROLLBACK

-- re-runnable: empty the tables, children first
DELETE FROM reservation;
DELETE FROM event;
DELETE FROM permit_status;
DELETE FROM requestor;
DELETE FROM organization;
DELETE FROM facility;
DELETE FROM park;
DELETE FROM event_type;
DELETE FROM event_category;

-- 1. EVENT_CATEGORY (expected 3)
INSERT INTO event_category (category_name)
SELECT DISTINCT category_name FROM stg_clean ORDER BY category_name;

-- 2. EVENT_TYPE (expected 59)
INSERT INTO event_type (category_id, type_name)
SELECT DISTINCT c.category_id, s.type_name
  FROM stg_clean s JOIN event_category c ON c.category_name = s.category_name
 ORDER BY c.category_id, s.type_name;

-- 3. PARK (expected 351)
INSERT INTO park (park_id)
SELECT DISTINCT park_id FROM stg_clean WHERE park_id IS NOT NULL;

-- 4. FACILITY (expected 1,923): a facility belongs to one park (checked in Phase II)
INSERT INTO facility (facility_name, park_id)
SELECT facility_name, MAX(park_id) FROM stg_clean GROUP BY facility_name ORDER BY facility_name;

-- 5. ORGANIZATION (expected 621)
INSERT INTO organization (organization_name)
SELECT DISTINCT org_name FROM stg_clean WHERE org_name IS NOT NULL ORDER BY org_name;

-- 6. REQUESTOR (expected 10,845: 10,842 codes + 3 system accounts)
INSERT INTO requestor (requestor_code, is_system_account)
SELECT req_code,
       CASE WHEN req_code IN ('Permit Holder Account', 'Place Holder Account', 'UNKNOWN') THEN 'Y' ELSE 'N' END
  FROM (SELECT DISTINCT req_code FROM stg_clean)
 ORDER BY req_code;

-- 7. PERMIT_STATUS: the 6 statuses in the data + the 2 the publisher documents (expected 8)
INSERT INTO permit_status (status_code, status_name, status_meaning, occupies_facility)
SELECT 'APPROVED', 'Approved', 'A permit has been issued.', 'Y' FROM dual UNION ALL
SELECT 'TENTATIVE', 'Tentative', 'Pending/Tentative: the application is in good standing.', 'Y' FROM dual UNION ALL
SELECT 'ON_HOLD', 'On Hold', 'Application paused by the Park District; the slot is held.', 'Y' FROM dual UNION ALL
SELECT 'WAITING_DECISION', 'Waiting Decision', 'Application waiting for a Park District decision; the slot is held.', 'Y' FROM dual UNION ALL
SELECT 'COMPLETED', 'Completed', 'The event took place.', 'Y' FROM dual UNION ALL
SELECT 'STAGE_DENIED', 'Stage Denied', 'One segment of the application is denied (e.g. missing fees or documents); the application is considered denied.', 'N' FROM dual UNION ALL
SELECT 'DENIED', 'Denied', 'The applicant did not meet requirements; the event may not take place.', 'N' FROM dual UNION ALL
SELECT 'CANCELLED', 'Cancelled', 'The applicant told the Park District they will not hold the event.', 'N' FROM dual;

-- 8. EVENT (expected 18,024)
INSERT INTO event (requestor_id, organization_id, event_type_id, event_name, order_number)
SELECT DISTINCT r.requestor_id, o.organization_id, t.event_type_id, s.event_name, s.order_number
  FROM stg_clean s
  JOIN requestor r       ON r.requestor_code = s.req_code
  LEFT JOIN organization o ON o.organization_name = s.org_name
  JOIN event_category c  ON c.category_name = s.category_name
  JOIN event_type t      ON t.category_id = c.category_id AND t.type_name = s.type_name;

-- 9. RESERVATION (expected 87,385). DECODE matches NULL with NULL for the optional columns.
INSERT INTO reservation (event_id, facility_id, start_date, end_date, exclusive_use, status_code)
SELECT e.event_id, f.facility_id, s.start_date, s.end_date, s.exclusive_use, s.status_code
  FROM stg_clean s
  JOIN requestor r       ON r.requestor_code = s.req_code
  LEFT JOIN organization o ON o.organization_name = s.org_name
  JOIN event_category c  ON c.category_name = s.category_name
  JOIN event_type t      ON t.category_id = c.category_id AND t.type_name = s.type_name
  JOIN event e           ON e.requestor_id = r.requestor_id
                        AND DECODE(e.organization_id, o.organization_id, 1, 0) = 1
                        AND e.event_type_id = t.event_type_id
                        AND e.event_name = s.event_name
                        AND DECODE(e.order_number, s.order_number, 1, 0) = 1
  JOIN facility f        ON f.facility_name = s.facility_name;

COMMIT;
WHENEVER SQLERROR CONTINUE

-- Optimizer statistics so execution plans use real row counts
EXEC DBMS_STATS.GATHER_SCHEMA_STATS(ownname => USER, cascade => TRUE);

-- Evidence: rows per table against the counts expected from the raw file
SELECT 'EVENT_CATEGORY' AS table_name, COUNT(*) AS loaded, 3 AS expected FROM event_category UNION ALL
SELECT 'EVENT_TYPE',     COUNT(*), 59    FROM event_type     UNION ALL
SELECT 'PARK',           COUNT(*), 351   FROM park           UNION ALL
SELECT 'FACILITY',       COUNT(*), 1923  FROM facility       UNION ALL
SELECT 'ORGANIZATION',   COUNT(*), 621   FROM organization   UNION ALL
SELECT 'REQUESTOR',      COUNT(*), 10845 FROM requestor      UNION ALL
SELECT 'PERMIT_STATUS',  COUNT(*), 8     FROM permit_status  UNION ALL
SELECT 'EVENT',          COUNT(*), 18024 FROM event          UNION ALL
SELECT 'RESERVATION',    COUNT(*), 87385 FROM reservation;
