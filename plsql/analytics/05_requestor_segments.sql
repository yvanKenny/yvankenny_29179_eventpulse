-- =====================================================================
-- Student : Yvan Kenny RUHUMURIZA   | Student ID : 29179
-- Group   : Tuesday (tue)           | Project    : EventPulse
-- Phase V - Analytics 05 : NTILE / DENSE_RANK (segmentation)
-- =====================================================================
-- Business question:
--   Do a few frequent applicants account for most of the bookings?
-- Window functions:
--   NTILE(4) OVER (ORDER BY reservations DESC)  -> splits requestors into
--     4 equal-sized groups, quartile 1 = the most active quarter
--   DENSE_RANK() OVER (ORDER BY reservations DESC) -> top applicants
--   RATIO_TO_REPORT -> each quartile's share of all bookings
-- System placeholder accounts (is_system_account = 'Y') are left out:
--   they are not real applicants.
-- How to read it:
--   If quartile 1 holds most of the reservations, the workload comes
--   from a small group of repeat customers (leagues, schools, race
--   organizers) - the anonymised codes still allow this analysis.
-- Decision it supports:
--   A fast-track or season-permit process for repeat applicants with a
--   high fn_requestor_approval_rate, freeing officers for new applicants.
-- =====================================================================
SET ECHO ON LINESIZE 200 PAGESIZE 100
@database/_check_pdb.sql
SPOOL screenshots/phase5_analytics_05_requestor_segments.txt
WITH per_requestor AS (
  SELECT q.requestor_code, COUNT(*) AS reservations, COUNT(DISTINCT e.event_id) AS events
    FROM reservation r
    JOIN event e     ON e.event_id = r.event_id
    JOIN requestor q ON q.requestor_id = e.requestor_id
   WHERE q.is_system_account = 'N'
   GROUP BY q.requestor_code
), segmented AS (
  SELECT requestor_code, reservations, events,
         NTILE(4)     OVER (ORDER BY reservations DESC, requestor_code) AS quartile,
         DENSE_RANK() OVER (ORDER BY reservations DESC)                 AS activity_rank
    FROM per_requestor
)
-- (a) the four segments
SELECT quartile, COUNT(*) AS requestors, SUM(reservations) AS reservations,
       ROUND(100 * RATIO_TO_REPORT(SUM(reservations)) OVER (), 1) AS pct_of_all_reservations,
       MIN(reservations) AS min_per_requestor, MAX(reservations) AS max_per_requestor
  FROM segmented
 GROUP BY quartile
 ORDER BY quartile;

-- (b) the 10 most active applicants and their approval track record
WITH per_requestor AS (
  SELECT q.requestor_code, COUNT(*) AS reservations
    FROM reservation r
    JOIN event e     ON e.event_id = r.event_id
    JOIN requestor q ON q.requestor_id = e.requestor_id
   WHERE q.is_system_account = 'N'
   GROUP BY q.requestor_code
)
SELECT activity_rank, requestor_code, reservations, fn_requestor_approval_rate(requestor_code) AS approval_pct
  FROM (SELECT requestor_code, reservations,
               DENSE_RANK() OVER (ORDER BY reservations DESC) AS activity_rank
          FROM per_requestor)
 WHERE activity_rank <= 10
 ORDER BY activity_rank, requestor_code;
SPOOL OFF
