-- =====================================================================
-- Student : Yvan Kenny RUHUMURIZA   | Student ID : 29179
-- Group   : Tuesday (tue)           | Project    : EventPulse
-- Phase V - Analytics 04 : LAG on dates (gap to the previous booking)
-- =====================================================================
-- Business question:
--   Which facilities were double-booked in the past, i.e. an approved
--   exclusive booking started before the previous one had ended?
--   This is the problem statement of EventPulse, measured.
-- Window function:
--   LAG(end_date) OVER (PARTITION BY facility ORDER BY start_date)
--     -> end of the previous approved exclusive booking of the same
--        facility. gap_days = start - previous end - 1:
--        gap >= 0  free days in between (0 = back to back)
--        gap <  0  OVERLAP: the facility was promised twice
-- How to read it:
--   In the loaded database (Dec 2026 run) there are 2,294 approved
--   exclusive facility-start-days with more than one event; the top of
--   this list names the venues where it happened most.
-- Decision it supports:
--   Which venues to switch to fn_facility_is_free checks first, and
--   which permits to review (some may really be shared use that was
--   recorded as exclusive).
-- =====================================================================
SET ECHO ON LINESIZE 200 PAGESIZE 100
@database/_check_pdb.sql
SPOOL screenshots/phase5_analytics_04_double_booking_lag.txt
COLUMN facility_name FORMAT A40
WITH approved AS (
  SELECT r.facility_id, r.start_date, r.end_date,
         LAG(r.end_date) OVER (PARTITION BY r.facility_id ORDER BY r.start_date, r.reservation_id) AS previous_end
    FROM reservation r
   WHERE r.status_code IN ('APPROVED', 'COMPLETED')
     AND r.exclusive_use = 'Y'
), gaps AS (
  SELECT facility_id, start_date, previous_end, start_date - previous_end - 1 AS gap_days
    FROM approved
   WHERE previous_end IS NOT NULL
)
SELECT f.facility_name, f.park_id,
       COUNT(*)                                          AS consecutive_pairs,
       SUM(CASE WHEN g.gap_days < 0 THEN 1 ELSE 0 END)   AS overlaps,
       SUM(CASE WHEN g.gap_days = 0 THEN 1 ELSE 0 END)   AS back_to_back,
       ROUND(AVG(CASE WHEN g.gap_days >= 0 THEN g.gap_days END), 1) AS avg_free_days_between
  FROM gaps g
  JOIN facility f ON f.facility_id = g.facility_id
 GROUP BY f.facility_name, f.park_id
HAVING SUM(CASE WHEN g.gap_days < 0 THEN 1 ELSE 0 END) > 0
 ORDER BY overlaps DESC, f.facility_name
 FETCH FIRST 15 ROWS ONLY;
SPOOL OFF
