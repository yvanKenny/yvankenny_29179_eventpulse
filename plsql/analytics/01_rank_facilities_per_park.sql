-- =====================================================================
-- Student : Yvan Kenny RUHUMURIZA   | Student ID : 29179
-- Group   : Tuesday (tue)           | Project    : EventPulse
-- Phase V - Analytics 01 : RANK / RATIO_TO_REPORT
-- =====================================================================
-- Business question:
--   Inside each park, which facilities carry most of the bookings?
--   (2019 = last full year before COVID-19 closures)
-- Window functions:
--   RANK() OVER (PARTITION BY park ORDER BY reservations DESC)
--     -> position of the facility inside its own park (ties share a rank)
--   RATIO_TO_REPORT(reservations) OVER (PARTITION BY park)
--     -> the facility's share of all bookings in that park
-- How to read it:
--   A facility with rank 1 and a share above ~50 % is the park's
--   bottleneck: when it is busy, the park effectively has no venue.
-- Decision it supports:
--   Where to spend maintenance money first, and which second-ranked
--   facility in the same park to offer when the first is taken
--   (input to prc_next_free_start / the "Venue free? No" branch).
-- =====================================================================
SET ECHO ON LINESIZE 200 PAGESIZE 100
@database/_check_pdb.sql
SPOOL screenshots/phase5_analytics_01_rank_facilities_per_park.txt
COLUMN facility_name FORMAT A40
WITH usage_2019 AS (
  SELECT f.park_id, f.facility_name, COUNT(*) AS reservations
    FROM reservation r
    JOIN facility f ON f.facility_id = r.facility_id
   WHERE r.start_date >= DATE '2019-01-01' AND r.start_date < DATE '2020-01-01'
     AND f.park_id IS NOT NULL
   GROUP BY f.park_id, f.facility_name
), ranked AS (
  SELECT park_id, facility_name, reservations,
         RANK() OVER (PARTITION BY park_id ORDER BY reservations DESC)               AS rank_in_park,
         ROUND(100 * RATIO_TO_REPORT(reservations) OVER (PARTITION BY park_id), 1)  AS pct_of_park,
         SUM(reservations) OVER (PARTITION BY park_id)                               AS park_total
    FROM usage_2019
)
SELECT park_id, park_total, rank_in_park, facility_name, reservations, pct_of_park
  FROM ranked
 WHERE rank_in_park <= 3
 ORDER BY park_total DESC, park_id, rank_in_park
 FETCH FIRST 30 ROWS ONLY;
SPOOL OFF
