-- =====================================================================
-- Student : Yvan Kenny RUHUMURIZA   | Student ID : 29179
-- Group   : Tuesday (tue)           | Project    : EventPulse
-- Phase V - Analytics 03 : running total (SUM ... OVER ORDER BY)
-- =====================================================================
-- Business question:
--   When in the year does the booking season happen, and by which month
--   is half of the year's demand already behind us? (2019)
-- Window functions:
--   SUM(reservations) OVER (ORDER BY month ROWS UNBOUNDED PRECEDING)
--     -> running total from January to the current month
--   SUM(reservations) OVER ()  -> the year total, to turn it into a %
-- How to read it:
--   Chicago's outdoor season is summer; the cumulative % should climb
--   steeply from May to September. The month where cum_pct passes 50 %
--   is the middle of the season.
-- Decision it supports:
--   When to hire seasonal gate staff and when to open applications
--   (e.g. open the summer queue early enough that most requests are
--   decided before the peak months).
-- =====================================================================
SET ECHO ON LINESIZE 200 PAGESIZE 100
@database/_check_pdb.sql
SPOOL screenshots/phase5_analytics_03_running_total_by_month.txt
WITH monthly AS (
  SELECT TRUNC(start_date, 'MM') AS month, COUNT(*) AS reservations
    FROM reservation
   WHERE start_date >= DATE '2019-01-01' AND start_date < DATE '2020-01-01'
   GROUP BY TRUNC(start_date, 'MM')
)
SELECT TO_CHAR(month, 'YYYY-MM') AS month,
       reservations,
       SUM(reservations) OVER (ORDER BY month ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) AS running_total,
       ROUND(100 * SUM(reservations) OVER (ORDER BY month ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW)
             / SUM(reservations) OVER (), 1) AS cum_pct,
       ROUND(AVG(reservations) OVER (ORDER BY month ROWS BETWEEN 2 PRECEDING AND CURRENT ROW)) AS moving_avg_3m
  FROM monthly
 ORDER BY month;
SPOOL OFF
