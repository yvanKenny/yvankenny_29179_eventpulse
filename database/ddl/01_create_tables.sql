-- =====================================================================
-- Student : Yvan Kenny RUHUMURIZA   | Student ID : 29179
-- Group   : Tuesday (tue)           | Project    : EventPulse
-- Phase IV - Script 01 : create the 9 tables (parents before children)
-- Run as  : yvan_admin in tue_29179_yvan_eventpulse_db
--   sqlplus yvan_admin/<your_password>@//localhost:1521/tue_29179_yvan_eventpulse_db
-- =====================================================================
-- Columns, data types, NOT NULL (named nn_<table>_<column>) and DEFAULT
-- values are defined here; PK/UQ/CK/FK are added, named, in 02.
-- Sizes come from the longest cleaned value in the raw file plus room:
--   requestor 21 -> 30, organization 50 -> 100, facility 40 -> 100,
--   type 40 -> 60, event name 111 -> 200, order number 7 digits -> 8,
--   park number 9310 -> NUMBER(5).
-- All tables live in the Phase III data tablespace eventpulse_data.
-- =====================================================================

SET ECHO ON
@database/_check_pdb.sql

-- Re-runnable: drop children first if the tables already exist
BEGIN
  FOR t IN (SELECT table_name FROM user_tables
             WHERE table_name IN ('RESERVATION','EVENT','REQUESTOR','ORGANIZATION','PERMIT_STATUS',
                                  'FACILITY','PARK','EVENT_TYPE','EVENT_CATEGORY')
             ORDER BY DECODE(table_name,'RESERVATION',1,'EVENT',2,'FACILITY',3,'EVENT_TYPE',4,5)) LOOP
    EXECUTE IMMEDIATE 'DROP TABLE ' || t.table_name || ' CASCADE CONSTRAINTS PURGE';
  END LOOP;
END;
/

-- ---------- parent (lookup) tables ----------
CREATE TABLE event_category (
  category_id    NUMBER(3)     GENERATED ALWAYS AS IDENTITY CONSTRAINT nn_event_category_id NOT NULL,
  category_name  VARCHAR2(40)  CONSTRAINT nn_event_category_name NOT NULL
) TABLESPACE eventpulse_data;

CREATE TABLE event_type (
  event_type_id  NUMBER(5)     GENERATED ALWAYS AS IDENTITY CONSTRAINT nn_event_type_id NOT NULL,
  category_id    NUMBER(3)     CONSTRAINT nn_event_type_category_id NOT NULL,
  type_name      VARCHAR2(60)  CONSTRAINT nn_event_type_type_name NOT NULL
) TABLESPACE eventpulse_data;

CREATE TABLE park (
  park_id        NUMBER(5)     CONSTRAINT nn_park_park_id NOT NULL   -- natural key: Park District number
) TABLESPACE eventpulse_data;

CREATE TABLE facility (
  facility_id    NUMBER(6)     GENERATED ALWAYS AS IDENTITY CONSTRAINT nn_facility_id NOT NULL,
  facility_name  VARCHAR2(100) CONSTRAINT nn_facility_name NOT NULL,
  park_id        NUMBER(5)                                         -- NULL: facility spans parks
) TABLESPACE eventpulse_data;

CREATE TABLE organization (
  organization_id   NUMBER(6)     GENERATED ALWAYS AS IDENTITY CONSTRAINT nn_organization_id NOT NULL,
  organization_name VARCHAR2(100) CONSTRAINT nn_organization_name NOT NULL
) TABLESPACE eventpulse_data;

CREATE TABLE requestor (
  requestor_id      NUMBER(6)     GENERATED ALWAYS AS IDENTITY CONSTRAINT nn_requestor_id NOT NULL,
  requestor_code    VARCHAR2(30)  CONSTRAINT nn_requestor_code NOT NULL,
  is_system_account CHAR(1)       DEFAULT 'N' CONSTRAINT nn_requestor_is_system NOT NULL
) TABLESPACE eventpulse_data;

CREATE TABLE permit_status (
  status_code       VARCHAR2(20)  CONSTRAINT nn_permit_status_code NOT NULL,   -- natural key
  status_name       VARCHAR2(30)  CONSTRAINT nn_permit_status_name NOT NULL,
  status_meaning    VARCHAR2(300),
  occupies_facility CHAR(1)       DEFAULT 'Y' CONSTRAINT nn_permit_status_occupies NOT NULL
) TABLESPACE eventpulse_data;

-- ---------- child tables ----------
CREATE TABLE event (
  event_id         NUMBER(8)     GENERATED ALWAYS AS IDENTITY CONSTRAINT nn_event_id NOT NULL,
  requestor_id     NUMBER(6)     CONSTRAINT nn_event_requestor_id NOT NULL,
  organization_id  NUMBER(6),                                        -- most permits name none
  event_type_id    NUMBER(5)     CONSTRAINT nn_event_event_type_id NOT NULL,
  event_name       VARCHAR2(200) CONSTRAINT nn_event_event_name NOT NULL,
  order_number     NUMBER(8),                                        -- Park District permit number
  recorded_on      DATE          DEFAULT SYSDATE CONSTRAINT nn_event_recorded_on NOT NULL
) TABLESPACE eventpulse_data;

CREATE TABLE reservation (
  reservation_id   NUMBER(9)     GENERATED ALWAYS AS IDENTITY CONSTRAINT nn_reservation_id NOT NULL,
  event_id         NUMBER(8)     CONSTRAINT nn_reservation_event_id NOT NULL,
  facility_id      NUMBER(6)     CONSTRAINT nn_reservation_facility_id NOT NULL,
  start_date       DATE          CONSTRAINT nn_reservation_start_date NOT NULL,
  end_date         DATE          CONSTRAINT nn_reservation_end_date NOT NULL,
  exclusive_use    CHAR(1)       DEFAULT 'Y' CONSTRAINT nn_reservation_exclusive NOT NULL,
  status_code      VARCHAR2(20)  DEFAULT 'TENTATIVE' CONSTRAINT nn_reservation_status NOT NULL,
  recorded_on      DATE          DEFAULT SYSDATE CONSTRAINT nn_reservation_recorded_on NOT NULL
) TABLESPACE eventpulse_data;

-- ---------- table comments (visible in the data dictionary) ----------
COMMENT ON TABLE event_category IS 'Broad kind of booking: Permit, Administrative Reservation, Venue Rental';
COMMENT ON TABLE event_type     IS 'Permit type within a category (from Event Type after the first " - ")';
COMMENT ON TABLE park           IS 'Chicago Park District park, identified by its park number';
COMMENT ON TABLE facility       IS 'Bookable venue (field, grove, beach, room) inside a park';
COMMENT ON TABLE organization   IS 'Organization an event is held for';
COMMENT ON TABLE requestor      IS 'Anonymised applicant (REQ-nnnnn) or system placeholder account';
COMMENT ON TABLE permit_status  IS 'Life-cycle status of a reservation and whether it keeps the facility busy';
COMMENT ON TABLE event          IS 'One permitted event; reserves one or more facilities';
COMMENT ON TABLE reservation    IS 'Junction EVENT-FACILITY: one facility reserved for one event over a date range';

-- Evidence
SELECT table_name, tablespace_name, num_rows FROM user_tables
 WHERE table_name IN ('EVENT_CATEGORY','EVENT_TYPE','PARK','FACILITY','ORGANIZATION',
                      'REQUESTOR','PERMIT_STATUS','EVENT','RESERVATION')
 ORDER BY table_name;
