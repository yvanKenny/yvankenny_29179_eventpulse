-- =====================================================================
-- Student : Yvan Kenny RUHUMURIZA   | Student ID : 29179
-- Group   : Tuesday (tue)           | Project    : EventPulse
-- Phase VI - Script 01 : HOLIDAYS and AUDIT_LOG tables
-- Run as  : yvan_admin in tue_29179_yvan_eventpulse_db (after Phase V)
-- =====================================================================
-- HOLIDAYS  : public holidays (Rwanda). is_recurring = 'Y' means the
--             same day and month every year (1 January, 4 July ...), so
--             the table does not have to be refilled each year. Holidays
--             that move (Good Friday, Easter Monday, Eid, Umuganura) are
--             stored with their exact date, is_recurring = 'N'.
-- AUDIT_LOG : one row per INSERT/UPDATE/DELETE statement attempted on a
--             protected table: who, when, from where, which table and
--             operation, ALLOWED or DENIED, why, and how many rows.
-- =====================================================================

SET ECHO ON
@database/_check_pdb.sql

BEGIN
  FOR t IN (SELECT table_name FROM user_tables WHERE table_name IN ('HOLIDAYS','AUDIT_LOG')) LOOP
    EXECUTE IMMEDIATE 'DROP TABLE ' || DBMS_ASSERT.SIMPLE_SQL_NAME(t.table_name) || ' PURGE';
  END LOOP;
END;
/

CREATE TABLE holidays (
  holiday_id    NUMBER(5)     GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_holidays PRIMARY KEY USING INDEX TABLESPACE eventpulse_idx,
  holiday_date  DATE          CONSTRAINT nn_holidays_date NOT NULL,
  holiday_name  VARCHAR2(80)  CONSTRAINT nn_holidays_name NOT NULL,
  is_recurring  CHAR(1)       DEFAULT 'N' CONSTRAINT nn_holidays_recurring NOT NULL,
  note          VARCHAR2(200),
  CONSTRAINT uq_holidays_date   UNIQUE (holiday_date) USING INDEX TABLESPACE eventpulse_idx,
  CONSTRAINT ck_holidays_day    CHECK (holiday_date = TRUNC(holiday_date)),
  CONSTRAINT ck_holidays_recurring CHECK (is_recurring IN ('Y','N'))
) TABLESPACE eventpulse_data;

COMMENT ON TABLE holidays IS 'Public holidays: no INSERT/UPDATE/DELETE on protected tables on these days';

CREATE TABLE audit_log (
  audit_id       NUMBER(12)     GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_audit_log PRIMARY KEY USING INDEX TABLESPACE eventpulse_idx,
  db_user        VARCHAR2(128)  DEFAULT SYS_CONTEXT('USERENV','SESSION_USER') CONSTRAINT nn_audit_log_db_user NOT NULL,
  os_user        VARCHAR2(128)  DEFAULT SYS_CONTEXT('USERENV','OS_USER'),
  client_host    VARCHAR2(128)  DEFAULT SYS_CONTEXT('USERENV','HOST'),
  client_module  VARCHAR2(64)   DEFAULT SYS_CONTEXT('USERENV','MODULE'),
  action_time    TIMESTAMP      DEFAULT SYSTIMESTAMP CONSTRAINT nn_audit_log_time NOT NULL,
  checked_date   DATE           CONSTRAINT nn_audit_log_checked_date NOT NULL,   -- the day the rule was checked for
  simulated      CHAR(1)        DEFAULT 'N' CONSTRAINT nn_audit_log_simulated NOT NULL, -- Y = test clock was used
  table_name     VARCHAR2(30)   CONSTRAINT nn_audit_log_table NOT NULL,
  operation      VARCHAR2(6)    CONSTRAINT nn_audit_log_operation NOT NULL,
  result         VARCHAR2(7)    CONSTRAINT nn_audit_log_result NOT NULL,
  reason         VARCHAR2(400),
  rows_affected  NUMBER,
  CONSTRAINT ck_audit_log_operation CHECK (operation IN ('INSERT','UPDATE','DELETE')),
  CONSTRAINT ck_audit_log_result    CHECK (result IN ('ALLOWED','DENIED')),
  CONSTRAINT ck_audit_log_simulated CHECK (simulated IN ('Y','N'))
) TABLESPACE eventpulse_data;

CREATE INDEX idx_audit_log_time ON audit_log (action_time) TABLESPACE eventpulse_idx;
CREATE INDEX idx_audit_log_user_result ON audit_log (db_user, result) TABLESPACE eventpulse_idx;

COMMENT ON TABLE audit_log IS 'Every DML attempt on a protected table, ALLOWED or DENIED (append-only)';

-- ---------- Rwanda public holidays ----------
-- recurring: the year stored is only a reference; day + month are used
INSERT INTO holidays (holiday_date, holiday_name, is_recurring) VALUES (DATE '2026-01-01', 'New Year''s Day', 'Y');
INSERT INTO holidays (holiday_date, holiday_name, is_recurring) VALUES (DATE '2026-01-02', 'Day after New Year''s Day', 'Y');
INSERT INTO holidays (holiday_date, holiday_name, is_recurring) VALUES (DATE '2026-02-01', 'National Heroes'' Day', 'Y');
INSERT INTO holidays (holiday_date, holiday_name, is_recurring) VALUES (DATE '2026-04-07', 'Genocide against the Tutsi Memorial Day', 'Y');
INSERT INTO holidays (holiday_date, holiday_name, is_recurring) VALUES (DATE '2026-05-01', 'Labour Day', 'Y');
INSERT INTO holidays (holiday_date, holiday_name, is_recurring) VALUES (DATE '2026-07-01', 'Independence Day', 'Y');
INSERT INTO holidays (holiday_date, holiday_name, is_recurring) VALUES (DATE '2026-07-04', 'Liberation Day', 'Y');
INSERT INTO holidays (holiday_date, holiday_name, is_recurring) VALUES (DATE '2026-08-15', 'Assumption Day', 'Y');
INSERT INTO holidays (holiday_date, holiday_name, is_recurring) VALUES (DATE '2026-12-25', 'Christmas Day', 'Y');
INSERT INTO holidays (holiday_date, holiday_name, is_recurring) VALUES (DATE '2026-12-26', 'Boxing Day', 'Y');
-- movable: exact dates for 2027
INSERT INTO holidays (holiday_date, holiday_name, is_recurring, note) VALUES (DATE '2027-03-26', 'Good Friday', 'N', 'Easter 2027 = 28 March');
INSERT INTO holidays (holiday_date, holiday_name, is_recurring, note) VALUES (DATE '2027-03-29', 'Easter Monday', 'N', 'Easter 2027 = 28 March');
INSERT INTO holidays (holiday_date, holiday_name, is_recurring, note) VALUES (DATE '2027-08-06', 'Umuganura Day', 'N', 'first Friday of August');
INSERT INTO holidays (holiday_date, holiday_name, is_recurring, note) VALUES (DATE '2027-03-10', 'Eid al-Fitr', 'N', 'expected date; confirm when announced');
INSERT INTO holidays (holiday_date, holiday_name, is_recurring, note) VALUES (DATE '2027-05-17', 'Eid al-Adha', 'N', 'expected date; confirm when announced');
COMMIT;

SELECT holiday_date, holiday_name, is_recurring, note FROM holidays ORDER BY TO_CHAR(holiday_date, 'MMDD');
