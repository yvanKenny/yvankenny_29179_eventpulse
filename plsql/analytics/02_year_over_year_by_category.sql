-- =====================================================================
-- Student : Yvan Kenny RUHUMURIZA   | Student ID : 29179
-- Group   : Tuesday (tue)           | Project    : EventPulse
-- Phase V - Analytics 02 : LAG (comparison with the previous row)
-- =====================================================================
-- Business question:
--   Is demand for each kind of booking growing or shrinking from one
--   year to the next?
-- Window function:
--   LAG(reservations) OVER (PARTITION BY category ORDER BY year)
--     -> the same category's count in the previous year, on the same row,
--        so growth = (this year - last year) / last year.
-- How to read it:
--   Raw-file counts by start year: 2012 5,533 / 2013 8,989 / 2014 11,928 /
--   2015 14,757 / 2016 14,451 / 2017 11,360 / 2018 11,181 / 2019 10,472 /
--   2020 5,816. Expect growth to 2015, a slow decline 2016-2019 and a
--   sharp fall in 2020 (COVID-19). The per-category split shows whether
--   the decline is in public permits or in venue rentals.
-- Decision it supports:
--   How many permit officers to plan for next season per category, and
--   whether a falling category needs a price or process review.
-- =====================================================================
SET ECHO ON LINESIZE 200 PAGESIZE 100
@database/_check_pdb.sql
SPOOL screenshots/phase5_analytics_02_year_over_year_by_category.txt
COLUMN category_name FORMAT A28
WITH yearly AS (
  SELECT c.category_name, EXTRACT(YEAR FROM r.start_date) AS year, COUNT(*) AS reservations
    FROM reservation r
    JOIN event e          ON e.event_id = r.event_id
    JOIN event_type t     ON t.event_type_id = e.event_type_id
    JOIN event_category c ON c.category_id = t.category_id
   GROUP BY c.category_name, EXTRACT(YEAR FROM r.start_date)
)
SELECT category_name, year, reservations,
       LAG(reservations) OVER (PARTITION BY category_name ORDER BY year)       AS previous_year,
       reservations - LAG(reservations) OVER (PARTITION BY category_name ORDER BY year) AS change,
       ROUND(100 * (reservations - LAG(reservations) OVER (PARTITION BY category_name ORDER BY year))
             / NULLIF(LAG(reservations) OVER (PARTITION BY category_name ORDER BY year), 0), 1) AS growth_pct
  FROM yearly
 ORDER BY category_name, year;
SPOOL OFF
