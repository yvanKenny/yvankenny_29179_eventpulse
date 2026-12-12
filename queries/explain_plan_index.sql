-- =====================================================================
-- Student : Yvan Kenny RUHUMURIZA   | Student ID : 29179
-- Group   : Tuesday (tue)           | Project    : EventPulse
-- Phase IV - Execution plan BEFORE and AFTER the composite index
-- Run as  : yvan_admin in tue_29179_yvan_eventpulse_db (after 07)
-- Output  : SPOOL screenshots/phase4_explain_plan.txt
-- =====================================================================
-- Question asked on every new booking (the double-booking check):
--   "Which reservations of facility X overlap the dates D1..D2?"
-- Before: no index on (facility_id, start_date, end_date) -> the plan reads
--         the whole RESERVATION table (TABLE ACCESS FULL, ~87k rows).
-- After : idx_reservation_facility_dates -> INDEX RANGE SCAN on one facility.
-- Compare the "Operation", "Rows" and "Cost" columns of the two plans.
-- =====================================================================

SET ECHO ON LINESIZE 200 PAGESIZE 100
@database/_check_pdb.sql
SPOOL screenshots/phase4_explain_plan.txt

-- ---------- BEFORE: make the index invisible so the optimizer ignores it ----------
ALTER INDEX idx_reservation_facility_dates INVISIBLE;

EXPLAIN PLAN SET STATEMENT_ID = 'BEFORE' FOR
SELECT r.reservation_id, r.event_id, r.start_date, r.end_date, r.status_code
  FROM reservation r
 WHERE r.facility_id = (SELECT facility_id FROM facility WHERE facility_name = 'Washington Picnic Grove 01')
   AND r.start_date <= DATE '2019-06-30'
   AND r.end_date   >= DATE '2019-06-01';

SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY(NULL, 'BEFORE', 'TYPICAL'));

-- ---------- AFTER: index visible again ----------
ALTER INDEX idx_reservation_facility_dates VISIBLE;

EXPLAIN PLAN SET STATEMENT_ID = 'AFTER' FOR
SELECT r.reservation_id, r.event_id, r.start_date, r.end_date, r.status_code
  FROM reservation r
 WHERE r.facility_id = (SELECT facility_id FROM facility WHERE facility_name = 'Washington Picnic Grove 01')
   AND r.start_date <= DATE '2019-06-30'
   AND r.end_date   >= DATE '2019-06-01';

SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY(NULL, 'AFTER', 'TYPICAL'));

-- Side by side: cost of each plan
SELECT statement_id, MAX(cost) AS plan_cost,
       LISTAGG(DISTINCT operation || ' ' || options, ', ') WITHIN GROUP (ORDER BY operation) AS operations
  FROM plan_table
 WHERE statement_id IN ('BEFORE','AFTER')
 GROUP BY statement_id ORDER BY statement_id DESC;

-- Actual run with the index (rows returned)
SELECT r.reservation_id, r.start_date, r.end_date, r.status_code
  FROM reservation r
 WHERE r.facility_id = (SELECT facility_id FROM facility WHERE facility_name = 'Washington Picnic Grove 01')
   AND r.start_date <= DATE '2019-06-30'
   AND r.end_date   >= DATE '2019-06-01';

-- The function-based index at work: case-insensitive facility search
EXPLAIN PLAN SET STATEMENT_ID = 'FBI' FOR
SELECT facility_id, facility_name FROM facility WHERE UPPER(facility_name) LIKE 'WASHINGTON PICNIC%';
SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY(NULL, 'FBI', 'BASIC'));

DELETE FROM plan_table WHERE statement_id IN ('BEFORE','AFTER','FBI');
COMMIT;
SPOOL OFF
