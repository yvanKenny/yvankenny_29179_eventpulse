-- =====================================================================
-- Student : Yvan Kenny RUHUMURIZA   | Student ID : 29179
-- Group   : Tuesday (tue)           | Project    : EventPulse
-- Phase IV - Script 09 : demonstrate the delete rules on real rows
-- Run as  : yvan_admin in tue_29179_yvan_eventpulse_db (after 07)
-- Output  : SPOOL screenshots/phase4_09_cascade_tests.txt
-- =====================================================================
-- ON DELETE CASCADE : fk_reservation_event      (event #26932 -> its 3 reservations)
-- ON DELETE SET NULL: fk_facility_park          (park 21 -> its 44 facilities)
--                     fk_event_organization     (Chicago Run -> its 7 events)
-- NO ACTION         : fk_event_requestor, fk_reservation_facility (delete refused)
-- Everything is rolled back at the end: the data is unchanged afterwards.
-- =====================================================================

SET ECHO ON FEEDBACK ON LINESIZE 200
@database/_check_pdb.sql
SPOOL screenshots/phase4_09_cascade_tests.txt
WHENEVER SQLERROR CONTINUE
SAVEPOINT before_delete_rules;

PROMPT ===== 1. ON DELETE CASCADE: delete event #26932 (Chicago Run, REQ-00419)
SELECT e.event_id, e.event_name, COUNT(r.reservation_id) AS reservations_before
  FROM event e LEFT JOIN reservation r ON r.event_id = e.event_id
 -- expected 3
 WHERE e.order_number = 26932 GROUP BY e.event_id, e.event_name;
-- 87385
SELECT COUNT(*) AS all_reservations_before FROM reservation;
DELETE FROM event WHERE order_number = 26932;
-- 87382: 3 removed with the event
SELECT COUNT(*) AS all_reservations_after FROM reservation;
-- 0
SELECT COUNT(*) AS reservations_of_26932_after FROM vw_reservation_details WHERE order_number = 26932;

PROMPT ===== 2. ON DELETE SET NULL: delete park 21
-- expected 44
SELECT COUNT(*) AS facilities_in_park_21_before FROM facility WHERE park_id = 21;
-- the lakefront-wide facility(ies)
SELECT COUNT(*) AS facilities_without_park_before FROM facility WHERE park_id IS NULL;
DELETE FROM park WHERE park_id = 21;
-- expected 0
SELECT COUNT(*) AS facilities_in_park_21_after FROM facility WHERE park_id = 21;
-- before + 44: kept, park set to NULL
SELECT COUNT(*) AS facilities_without_park_after FROM facility WHERE park_id IS NULL;
-- still 1923
SELECT COUNT(*) AS facilities_total_after FROM facility;

PROMPT ===== 3. ON DELETE SET NULL: delete organization 'Chicago Run'
SELECT COUNT(*) AS chicago_run_events_before
  FROM event e JOIN organization o ON o.organization_id = e.organization_id
 -- expected 6 (one was deleted in test 1)
 WHERE o.organization_name = 'Chicago Run';
SELECT COUNT(*) AS events_without_org_before FROM event WHERE organization_id IS NULL;
DELETE FROM organization WHERE organization_name = 'Chicago Run';
-- before + 6: events kept
SELECT COUNT(*) AS events_without_org_after FROM event WHERE organization_id IS NULL;

PROMPT ===== 4. NO ACTION: delete requestor REQ-00419, who filed events -> ORA-02292 (FK_EVENT_REQUESTOR)
DELETE FROM requestor WHERE requestor_code = 'REQ-00419';
-- expected 1
SELECT COUNT(*) AS requestor_still_there FROM requestor WHERE requestor_code = 'REQ-00419';

PROMPT ===== 5. NO ACTION: delete a booked facility -> ORA-02292 (FK_RESERVATION_FACILITY)
DELETE FROM facility WHERE facility_name = 'Washington Picnic Grove 02';
SELECT COUNT(*) AS facility_still_there FROM facility WHERE facility_name = 'Washington Picnic Grove 02';

PROMPT ===== 6. NO ACTION: delete a status still in use -> ORA-02292 (FK_RESERVATION_PERMIT_STATUS)
DELETE FROM permit_status WHERE status_code = 'APPROVED';

ROLLBACK TO SAVEPOINT before_delete_rules;
ROLLBACK;
PROMPT ===== Rolled back: data restored.
SELECT (SELECT COUNT(*) FROM reservation) AS reservations, (SELECT COUNT(*) FROM park) AS parks,
       -- 87385, 351, 621
       (SELECT COUNT(*) FROM organization) AS organizations FROM dual;
SPOOL OFF
