-- =====================================================================
-- Student : Yvan Kenny RUHUMURIZA   | Student ID : 29179
-- Group   : Tuesday (tue)           | Project    : EventPulse
-- Phase IV - Script 03 : indexes (stored in eventpulse_idx)
-- Run as  : yvan_admin in tue_29179_yvan_eventpulse_db (after 02)
-- =====================================================================
-- Foreign keys already covered by the leading column of a PK/UQ index
-- (Oracle can use these, so no extra index is needed):
--   event_type.category_id  -> uq_event_type_cat_name (category_id, type_name)
--   event.requestor_id      -> uq_event_natural_key   (requestor_id, ...)
--   reservation.event_id    -> uq_reservation_event_fac_start (event_id, ...)
-- Every other foreign key gets its own index below.
-- Execution plan before/after: queries/explain_plan_index.sql
-- =====================================================================

SET ECHO ON
@database/_check_pdb.sql

-- FK event.organization_id: joins to ORGANIZATION; delete of an organization (SET NULL) must find its events
CREATE INDEX idx_event_organization_id ON event (organization_id) TABLESPACE eventpulse_idx;

-- FK event.event_type_id: joins to EVENT_TYPE and "events per type" reports
CREATE INDEX idx_event_event_type_id ON event (event_type_id) TABLESPACE eventpulse_idx;

-- FK facility.park_id: "facilities of a park"; delete of a park (SET NULL) must find its facilities
CREATE INDEX idx_facility_park_id ON facility (park_id) TABLESPACE eventpulse_idx;

-- COMPOSITE, covers FK reservation.facility_id: the double-booking check asks
-- "reservations of facility X that overlap dates D1..D2" on every new booking
CREATE INDEX idx_reservation_facility_dates ON reservation (facility_id, start_date, end_date) TABLESPACE eventpulse_idx;

-- FK reservation.status_code: filters such as "all TENTATIVE reservations" (12,033 of 87,385 rows)
CREATE INDEX idx_reservation_status_code ON reservation (status_code) TABLESPACE eventpulse_idx;

-- WHERE/ORDER BY on dates: monthly and yearly usage reports, calendar view
CREATE INDEX idx_reservation_start_date ON reservation (start_date) TABLESPACE eventpulse_idx;

-- FUNCTION-BASED: case-insensitive facility search from the app (WHERE UPPER(facility_name) LIKE 'WASHINGTON%')
CREATE INDEX idx_facility_upper_name ON facility (UPPER(facility_name)) TABLESPACE eventpulse_idx;

-- FUNCTION-BASED: case-insensitive event name search (WHERE UPPER(event_name) LIKE '%MARATHON%' uses a full index scan instead of the table)
CREATE INDEX idx_event_upper_name ON event (UPPER(event_name)) TABLESPACE eventpulse_idx;

-- Evidence: every index, its columns and tablespace
COLUMN index_name FORMAT A32
COLUMN column_name FORMAT A22
COLUMN table_name FORMAT A14
SELECT i.table_name, i.index_name, i.uniqueness, i.index_type, i.tablespace_name,
       c.column_position AS pos, c.column_name
  FROM user_indexes i
  JOIN user_ind_columns c ON c.index_name = i.index_name
 WHERE i.table_name IN ('EVENT_CATEGORY','EVENT_TYPE','PARK','FACILITY','ORGANIZATION',
                        'REQUESTOR','PERMIT_STATUS','EVENT','RESERVATION')
 ORDER BY i.table_name, i.index_name, c.column_position;
