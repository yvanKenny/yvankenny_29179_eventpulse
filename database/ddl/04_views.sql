-- =====================================================================
-- Student : Yvan Kenny RUHUMURIZA   | Student ID : 29179
-- Group   : Tuesday (tue)           | Project    : EventPulse
-- Phase IV - Script 04 : views
-- Run as  : yvan_admin in tue_29179_yvan_eventpulse_db (after 03)
-- =====================================================================
--   vw_reservation_details    reporting view: 7 tables joined into one readable row
--   vw_facility_monthly_usage summary view: bookings per facility per month (GROUP BY)
--   vw_event_type_summary     summary view: events, reservations, approval rate per type
--   vw_public_calendar        protected, WITH READ ONLY: approved bookings without requestor codes
--   vw_season_2020_desk       protected, WITH CHECK OPTION: the 2020 season desk can only
--                             create or move reservations inside the 2020 season
-- =====================================================================

SET ECHO ON
@database/_check_pdb.sql

-- 1. Reporting view
CREATE OR REPLACE VIEW vw_reservation_details AS
SELECT r.reservation_id,
       r.start_date, r.end_date, r.end_date - r.start_date + 1 AS booked_days,
       f.facility_name, f.park_id,
       e.event_id, e.event_name, e.order_number,
       c.category_name, t.type_name,
       q.requestor_code, o.organization_name,
       s.status_name, s.occupies_facility, r.exclusive_use
  FROM reservation r
  JOIN event e          ON e.event_id = r.event_id
  JOIN event_type t     ON t.event_type_id = e.event_type_id
  JOIN event_category c ON c.category_id = t.category_id
  JOIN requestor q      ON q.requestor_id = e.requestor_id
  LEFT JOIN organization o ON o.organization_id = e.organization_id
  JOIN facility f       ON f.facility_id = r.facility_id
  JOIN permit_status s  ON s.status_code = r.status_code;

-- 2. Summary view: how busy each facility is, month by month
CREATE OR REPLACE VIEW vw_facility_monthly_usage AS
SELECT f.facility_id, f.facility_name, f.park_id,
       TRUNC(r.start_date, 'MM')               AS usage_month,
       COUNT(*)                                AS reservations,
       COUNT(DISTINCT r.event_id)              AS events,
       SUM(r.end_date - r.start_date + 1)      AS booked_days,
       SUM(CASE WHEN r.exclusive_use = 'N' THEN 1 ELSE 0 END) AS shared_use_reservations
  FROM reservation r
  JOIN facility f ON f.facility_id = r.facility_id
 GROUP BY f.facility_id, f.facility_name, f.park_id, TRUNC(r.start_date, 'MM');

-- 3. Summary view: demand and approval per permit type
CREATE OR REPLACE VIEW vw_event_type_summary AS
SELECT c.category_name, t.type_name,
       COUNT(DISTINCT e.event_id) AS events,
       COUNT(r.reservation_id)    AS reservations,
       ROUND(100 * SUM(CASE WHEN r.status_code IN ('APPROVED','COMPLETED') THEN 1 ELSE 0 END)
             / NULLIF(COUNT(r.reservation_id), 0), 1) AS approved_pct
  FROM event_type t
  JOIN event_category c ON c.category_id = t.category_id
  LEFT JOIN event e       ON e.event_type_id = t.event_type_id
  LEFT JOIN reservation r ON r.event_id = e.event_id
 GROUP BY c.category_name, t.type_name;

-- 4. Protected view WITH READ ONLY: what the public calendar / innovation app may show.
--    No requestor code, no organization id; nobody can change data through it.
CREATE OR REPLACE VIEW vw_public_calendar AS
SELECT r.reservation_id, r.start_date, r.end_date, f.facility_name, f.park_id,
       e.event_name, t.type_name, r.exclusive_use
  FROM reservation r
  JOIN facility f   ON f.facility_id = r.facility_id
  JOIN event e      ON e.event_id = r.event_id
  JOIN event_type t ON t.event_type_id = e.event_type_id
 WHERE r.status_code IN ('APPROVED', 'COMPLETED')
WITH READ ONLY CONSTRAINT ro_vw_public_calendar;

-- 5. Protected view WITH CHECK OPTION: the 2020 season desk works only on 2020 bookings.
--    An INSERT/UPDATE through this view that would put a reservation outside 2020 fails
--    with ORA-01402, so the desk cannot rewrite earlier seasons' history.
CREATE OR REPLACE VIEW vw_season_2020_desk AS
SELECT reservation_id, event_id, facility_id, start_date, end_date, exclusive_use, status_code
  FROM reservation
 WHERE start_date >= DATE '2020-01-01' AND start_date < DATE '2021-01-01'
WITH CHECK OPTION CONSTRAINT ck_vw_season_2020_desk;

-- ---------- query each view (evidence) ----------
SET LINESIZE 220 PAGESIZE 60
COLUMN facility_name FORMAT A34
COLUMN event_name FORMAT A36
COLUMN type_name FORMAT A36
COLUMN category_name FORMAT A26

-- the demo permit #26932 through the reporting view
SELECT reservation_id, start_date, facility_name, event_name, order_number, type_name, requestor_code,
       organization_name, status_name
  FROM vw_reservation_details WHERE order_number = 26932;

-- the 5 busiest facility-months
SELECT * FROM (SELECT facility_name, park_id, TO_CHAR(usage_month,'YYYY-MM') AS month,
                      reservations, events, booked_days
                 FROM vw_facility_monthly_usage ORDER BY reservations DESC)
 WHERE ROWNUM <= 5;

-- permit types by demand
SELECT * FROM (SELECT * FROM vw_event_type_summary ORDER BY reservations DESC) WHERE ROWNUM <= 10;

-- next approved bookings in a park, as the public sees them
SELECT * FROM (SELECT start_date, facility_name, event_name, type_name
                 FROM vw_public_calendar WHERE park_id = 21 ORDER BY start_date DESC)
 WHERE ROWNUM <= 5;

SELECT COUNT(*) AS season_2020_reservations FROM vw_season_2020_desk;

-- protected views in the data dictionary (READ ONLY = 'O', CHECK OPTION = 'V')
SELECT table_name AS view_name, constraint_name, constraint_type
  FROM user_constraints WHERE table_name IN ('VW_PUBLIC_CALENDAR','VW_SEASON_2020_DESK');
