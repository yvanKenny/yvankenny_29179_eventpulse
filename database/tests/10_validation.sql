-- =====================================================================
-- Student : Yvan Kenny RUHUMURIZA   | Student ID : 29179
-- Group   : Tuesday (tue)           | Project    : EventPulse
-- Phase IV - Script 10 : validate the load
-- Run as  : yvan_admin in tue_29179_yvan_eventpulse_db (after 07)
-- Output  : SPOOL screenshots/phase4_10_validation.txt
-- =====================================================================

SET ECHO ON FEEDBACK ON LINESIZE 200 PAGESIZE 100
@database/_check_pdb.sql
SPOOL screenshots/phase4_10_validation.txt

PROMPT ===== 1. Row counts: raw file -> staging -> cleaned -> tables
SELECT 'raw file data rows'                AS stage, 94487 AS row_count, 'counted outside Oracle' AS explanation FROM dual UNION ALL
SELECT 'STG_PERMITS (staged)',             COUNT(*), 'must equal the raw file' FROM stg_permits UNION ALL
SELECT 'exact duplicates removed',         (SELECT rows_affected FROM clean_log WHERE step_no = 2), 'cleaning step 2' FROM dual UNION ALL
SELECT 'duplicate reservations removed',   (SELECT rows_affected FROM clean_log WHERE step_no = 13), 'cleaning step 13' FROM dual UNION ALL
SELECT 'STG_CLEAN (cleaned)',              COUNT(*), 'staged - step 2 - step 13' FROM stg_clean UNION ALL
SELECT 'RESERVATION (loaded)',             COUNT(*), 'one reservation per cleaned row' FROM reservation;

SELECT CASE WHEN (SELECT COUNT(*) FROM stg_permits)
                 - (SELECT rows_affected FROM clean_log WHERE step_no = 2)
                 - (SELECT rows_affected FROM clean_log WHERE step_no = 13)
                 = (SELECT COUNT(*) FROM reservation)
            THEN 'OK: staged rows - removed duplicates = reservations'
            ELSE 'MISMATCH: investigate' END AS reconciliation
  FROM dual;

PROMPT ===== 2. Distinct values in staging vs rows in each parent table
SELECT 'FACILITY' AS table_name, (SELECT COUNT(DISTINCT facility_name) FROM stg_clean) AS distinct_in_staging,
       (SELECT COUNT(*) FROM facility) AS rows_in_table FROM dual UNION ALL
SELECT 'PARK', (SELECT COUNT(DISTINCT park_id) FROM stg_clean), (SELECT COUNT(*) FROM park) FROM dual UNION ALL
SELECT 'ORGANIZATION', (SELECT COUNT(DISTINCT org_name) FROM stg_clean), (SELECT COUNT(*) FROM organization) FROM dual UNION ALL
SELECT 'REQUESTOR', (SELECT COUNT(DISTINCT req_code) FROM stg_clean), (SELECT COUNT(*) FROM requestor) FROM dual UNION ALL
SELECT 'EVENT_TYPE', (SELECT COUNT(DISTINCT category_name || '|' || type_name) FROM stg_clean), (SELECT COUNT(*) FROM event_type) FROM dual UNION ALL
SELECT 'PERMIT_STATUS', (SELECT COUNT(DISTINCT status_code) FROM stg_clean), (SELECT COUNT(*) FROM permit_status) FROM dual;
PROMPT PERMIT_STATUS has 2 more rows than staging: DENIED and CANCELLED are documented by the publisher but unused in the data.

PROMPT ===== 3. No child row without its parent (all must be 0)
SELECT 'reservation -> event' AS relationship, COUNT(*) AS orphans
  FROM reservation r WHERE NOT EXISTS (SELECT 1 FROM event e WHERE e.event_id = r.event_id) UNION ALL
SELECT 'reservation -> facility', COUNT(*)
  FROM reservation r WHERE NOT EXISTS (SELECT 1 FROM facility f WHERE f.facility_id = r.facility_id) UNION ALL
SELECT 'reservation -> permit_status', COUNT(*)
  FROM reservation r WHERE NOT EXISTS (SELECT 1 FROM permit_status s WHERE s.status_code = r.status_code) UNION ALL
SELECT 'event -> requestor', COUNT(*)
  FROM event e WHERE NOT EXISTS (SELECT 1 FROM requestor q WHERE q.requestor_id = e.requestor_id) UNION ALL
SELECT 'event -> organization', COUNT(*)
  FROM event e WHERE e.organization_id IS NOT NULL
   AND NOT EXISTS (SELECT 1 FROM organization o WHERE o.organization_id = e.organization_id) UNION ALL
SELECT 'event -> event_type', COUNT(*)
  FROM event e WHERE NOT EXISTS (SELECT 1 FROM event_type t WHERE t.event_type_id = e.event_type_id) UNION ALL
SELECT 'event_type -> event_category', COUNT(*)
  FROM event_type t WHERE NOT EXISTS (SELECT 1 FROM event_category c WHERE c.category_id = t.category_id) UNION ALL
SELECT 'facility -> park', COUNT(*)
  FROM facility f WHERE f.park_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM park p WHERE p.park_id = f.park_id) UNION ALL
SELECT 'event without any reservation', COUNT(*)
  FROM event e WHERE NOT EXISTS (SELECT 1 FROM reservation r WHERE r.event_id = e.event_id);

PROMPT ===== 4. Every constraint still ENABLED and VALIDATED
SELECT constraint_type AS type, status, validated, COUNT(*) AS constraints
  FROM user_constraints
 WHERE table_name IN ('EVENT_CATEGORY','EVENT_TYPE','PARK','FACILITY','ORGANIZATION',
                      'REQUESTOR','PERMIT_STATUS','EVENT','RESERVATION')
 GROUP BY constraint_type, status, validated ORDER BY constraint_type;

PROMPT ===== 5. Test queries
-- JOIN: the demo record end to end (raw line 13926)
COLUMN event_name FORMAT A30
COLUMN facility_name FORMAT A28
SELECT q.requestor_code, o.organization_name, f.park_id, f.facility_name, r.start_date, r.end_date,
       c.category_name, t.type_name, e.event_name, e.order_number, r.exclusive_use, s.status_name
  FROM reservation r
  JOIN event e ON e.event_id = r.event_id
  JOIN requestor q ON q.requestor_id = e.requestor_id
  LEFT JOIN organization o ON o.organization_id = e.organization_id
  JOIN event_type t ON t.event_type_id = e.event_type_id
  JOIN event_category c ON c.category_id = t.category_id
  JOIN facility f ON f.facility_id = r.facility_id
  JOIN permit_status s ON s.status_code = r.status_code
 WHERE e.order_number = 26932 AND f.facility_name = 'Washington Picnic Grove 01';

-- GROUP BY: reservations per year and status
SELECT EXTRACT(YEAR FROM start_date) AS year,
       SUM(CASE WHEN status_code = 'APPROVED' THEN 1 ELSE 0 END)  AS approved,
       SUM(CASE WHEN status_code = 'TENTATIVE' THEN 1 ELSE 0 END) AS tentative,
       COUNT(*) AS total
  FROM reservation GROUP BY EXTRACT(YEAR FROM start_date) ORDER BY year;

-- SUBQUERY: parks whose facilities were booked more than the average park
SELECT * FROM (
  SELECT f.park_id, COUNT(*) AS reservations
    FROM reservation r JOIN facility f ON f.facility_id = r.facility_id
   WHERE f.park_id IS NOT NULL
   GROUP BY f.park_id
  HAVING COUNT(*) > (SELECT AVG(cnt) FROM (SELECT COUNT(*) AS cnt FROM reservation r2
                                             JOIN facility f2 ON f2.facility_id = r2.facility_id
                                            WHERE f2.park_id IS NOT NULL GROUP BY f2.park_id))
   ORDER BY reservations DESC)
 WHERE ROWNUM <= 10;

-- SUBQUERY (correlated): approved exclusive bookings that overlap another event in the same facility
SELECT COUNT(*) AS overlapping_approved_reservations
  FROM reservation a
 WHERE a.status_code = 'APPROVED' AND a.exclusive_use = 'Y'
   AND EXISTS (SELECT 1 FROM reservation b
                WHERE b.facility_id = a.facility_id AND b.event_id <> a.event_id
                  AND b.status_code = 'APPROVED' AND b.exclusive_use = 'Y'
                  AND b.start_date <= a.end_date AND a.start_date <= b.end_date);

-- Main tables hold 100-500+ rows
SELECT table_name, num_rows FROM user_tables
 WHERE table_name IN ('FACILITY','ORGANIZATION','REQUESTOR','EVENT','RESERVATION','PARK') ORDER BY num_rows DESC;
SPOOL OFF
