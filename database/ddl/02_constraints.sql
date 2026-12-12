-- =====================================================================
-- Student : Yvan Kenny RUHUMURIZA   | Student ID : 29179
-- Group   : Tuesday (tue)           | Project    : EventPulse
-- Phase IV - Script 02 : primary, unique, check and foreign keys
-- Run as  : yvan_admin in tue_29179_yvan_eventpulse_db (after 01)
-- =====================================================================
-- Naming: pk_<table>, fk_<child>_<parent>, uq_<table>_<column>,
--         ck_<table>_<column>, nn_<table>_<column> (NOT NULL, in 01).
-- Unique/primary key indexes are stored in the index tablespace.
-- All constraints are created ENABLE VALIDATE (Oracle's default).
-- Delete rules (see docs/design/data_dictionary.md, FK decision table):
--   CASCADE  : fk_reservation_event
--   SET NULL : fk_facility_park, fk_event_organization
--   NO ACTION: all others
-- =====================================================================

SET ECHO ON
@database/_check_pdb.sql

-- ---------- primary keys ----------
ALTER TABLE event_category ADD CONSTRAINT pk_event_category PRIMARY KEY (category_id)    USING INDEX TABLESPACE eventpulse_idx;
ALTER TABLE event_type     ADD CONSTRAINT pk_event_type     PRIMARY KEY (event_type_id)  USING INDEX TABLESPACE eventpulse_idx;
ALTER TABLE park           ADD CONSTRAINT pk_park           PRIMARY KEY (park_id)        USING INDEX TABLESPACE eventpulse_idx;
ALTER TABLE facility       ADD CONSTRAINT pk_facility       PRIMARY KEY (facility_id)    USING INDEX TABLESPACE eventpulse_idx;
ALTER TABLE organization   ADD CONSTRAINT pk_organization   PRIMARY KEY (organization_id) USING INDEX TABLESPACE eventpulse_idx;
ALTER TABLE requestor      ADD CONSTRAINT pk_requestor      PRIMARY KEY (requestor_id)   USING INDEX TABLESPACE eventpulse_idx;
ALTER TABLE permit_status  ADD CONSTRAINT pk_permit_status  PRIMARY KEY (status_code)    USING INDEX TABLESPACE eventpulse_idx;
ALTER TABLE event          ADD CONSTRAINT pk_event          PRIMARY KEY (event_id)       USING INDEX TABLESPACE eventpulse_idx;
ALTER TABLE reservation    ADD CONSTRAINT pk_reservation    PRIMARY KEY (reservation_id) USING INDEX TABLESPACE eventpulse_idx;

-- ---------- unique keys ----------
ALTER TABLE event_category ADD CONSTRAINT uq_event_category_name  UNIQUE (category_name)               USING INDEX TABLESPACE eventpulse_idx;
ALTER TABLE event_type     ADD CONSTRAINT uq_event_type_cat_name  UNIQUE (category_id, type_name)      USING INDEX TABLESPACE eventpulse_idx;
ALTER TABLE facility       ADD CONSTRAINT uq_facility_name        UNIQUE (facility_name)               USING INDEX TABLESPACE eventpulse_idx;
ALTER TABLE organization   ADD CONSTRAINT uq_organization_name    UNIQUE (organization_name)           USING INDEX TABLESPACE eventpulse_idx;
ALTER TABLE requestor      ADD CONSTRAINT uq_requestor_code       UNIQUE (requestor_code)              USING INDEX TABLESPACE eventpulse_idx;
ALTER TABLE permit_status  ADD CONSTRAINT uq_permit_status_name   UNIQUE (status_name)                 USING INDEX TABLESPACE eventpulse_idx;
-- one event per requestor + organization + type + name + permit number
ALTER TABLE event          ADD CONSTRAINT uq_event_natural_key
      UNIQUE (requestor_id, organization_id, event_type_id, event_name, order_number) USING INDEX TABLESPACE eventpulse_idx;
-- an event cannot reserve the same facility twice starting the same day
ALTER TABLE reservation    ADD CONSTRAINT uq_reservation_event_fac_start
      UNIQUE (event_id, facility_id, start_date) USING INDEX TABLESPACE eventpulse_idx;

-- ---------- check constraints ----------
ALTER TABLE event_category ADD CONSTRAINT ck_event_category_name
      CHECK (category_name = TRIM(category_name));
ALTER TABLE park           ADD CONSTRAINT ck_park_park_id CHECK (park_id > 0);
ALTER TABLE requestor      ADD CONSTRAINT ck_requestor_is_system  CHECK (is_system_account IN ('Y','N'));
-- a real (non-system) requestor must carry an anonymised code, never a name
ALTER TABLE requestor      ADD CONSTRAINT ck_requestor_code
      CHECK (is_system_account = 'Y' OR REGEXP_LIKE(requestor_code, '^REQ-[0-9]{5}$'));
ALTER TABLE permit_status  ADD CONSTRAINT ck_permit_status_code   CHECK (status_code = UPPER(status_code));
ALTER TABLE permit_status  ADD CONSTRAINT ck_permit_status_occupies CHECK (occupies_facility IN ('Y','N'));
ALTER TABLE event          ADD CONSTRAINT ck_event_order_number   CHECK (order_number > 0);
ALTER TABLE event          ADD CONSTRAINT ck_event_event_name     CHECK (event_name = TRIM(event_name));
ALTER TABLE reservation    ADD CONSTRAINT ck_reservation_dates    CHECK (end_date >= start_date);
-- reservations are whole days (the source never has a time of day)
ALTER TABLE reservation    ADD CONSTRAINT ck_reservation_start_day CHECK (start_date = TRUNC(start_date));
ALTER TABLE reservation    ADD CONSTRAINT ck_reservation_exclusive CHECK (exclusive_use IN ('Y','N'));
-- the data covers 2012 onwards; a reservation longer than a year is a typing error
ALTER TABLE reservation    ADD CONSTRAINT ck_reservation_start_date
      CHECK (start_date >= DATE '2012-01-01' AND end_date - start_date <= 366);

-- ---------- foreign keys ----------
ALTER TABLE event_type  ADD CONSTRAINT fk_event_type_event_category
      -- NO ACTION
      FOREIGN KEY (category_id) REFERENCES event_category (category_id);
ALTER TABLE facility    ADD CONSTRAINT fk_facility_park
      FOREIGN KEY (park_id) REFERENCES park (park_id) ON DELETE SET NULL;
ALTER TABLE event       ADD CONSTRAINT fk_event_requestor
      -- NO ACTION
      FOREIGN KEY (requestor_id) REFERENCES requestor (requestor_id);
ALTER TABLE event       ADD CONSTRAINT fk_event_organization
      FOREIGN KEY (organization_id) REFERENCES organization (organization_id) ON DELETE SET NULL;
ALTER TABLE event       ADD CONSTRAINT fk_event_event_type
      -- NO ACTION
      FOREIGN KEY (event_type_id) REFERENCES event_type (event_type_id);
ALTER TABLE reservation ADD CONSTRAINT fk_reservation_event
      FOREIGN KEY (event_id) REFERENCES event (event_id) ON DELETE CASCADE;
ALTER TABLE reservation ADD CONSTRAINT fk_reservation_facility
      -- NO ACTION
      FOREIGN KEY (facility_id) REFERENCES facility (facility_id);
ALTER TABLE reservation ADD CONSTRAINT fk_reservation_permit_status
      -- NO ACTION
      FOREIGN KEY (status_code) REFERENCES permit_status (status_code);

-- ---------- safety net: no system-generated names ----------
-- Identity columns can receive an implicit NOT NULL constraint named SYS_C...;
-- rename any such constraint to nn_<table>_<column>.
SET SERVEROUTPUT ON
BEGIN
  FOR c IN (SELECT uc.table_name, uc.constraint_name, ucc.column_name
              FROM user_constraints uc
              JOIN user_cons_columns ucc ON ucc.constraint_name = uc.constraint_name
             WHERE uc.generated = 'GENERATED NAME'
               AND uc.constraint_type = 'C'
               AND uc.table_name IN ('EVENT_CATEGORY','EVENT_TYPE','PARK','FACILITY','ORGANIZATION',
                                     'REQUESTOR','PERMIT_STATUS','EVENT','RESERVATION')) LOOP
    EXECUTE IMMEDIATE 'ALTER TABLE ' || c.table_name || ' RENAME CONSTRAINT ' || c.constraint_name ||
                      ' TO ' || SUBSTR('nn_' || LOWER(c.table_name) || '_' || LOWER(c.column_name), 1, 128);
    DBMS_OUTPUT.PUT_LINE('Renamed ' || c.constraint_name || ' on ' || c.table_name || '.' || c.column_name);
  END LOOP;
END;
/

-- Evidence: every constraint, its type, status and validation
COLUMN table_name FORMAT A16
COLUMN constraint_name FORMAT A32
COLUMN r_constraint_name FORMAT A22
SELECT table_name, constraint_name, constraint_type AS type, status, validated, delete_rule, r_constraint_name
  FROM user_constraints
 WHERE table_name IN ('EVENT_CATEGORY','EVENT_TYPE','PARK','FACILITY','ORGANIZATION',
                      'REQUESTOR','PERMIT_STATUS','EVENT','RESERVATION')
 ORDER BY table_name, constraint_type, constraint_name;
