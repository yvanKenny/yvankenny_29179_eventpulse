-- =====================================================================
-- Student : Yvan Kenny RUHUMURIZA   | Student ID : 29179
-- Group   : Tuesday (tue)           | Project    : EventPulse
-- Phase V - Script 00 : allowed status changes, stored as data
-- Run as  : yvan_admin in tue_29179_yvan_eventpulse_db (after Phase IV)
-- =====================================================================
-- Which status may follow which is a business rule that can change.
-- Keeping it in a table (not in an IF in the code) means a new rule is
-- an INSERT, not a recompilation. prc_change_status reads this table.
-- =====================================================================

SET ECHO ON
@database/_check_pdb.sql

BEGIN
  EXECUTE IMMEDIATE 'DROP TABLE permit_status_transition PURGE';
EXCEPTION
  WHEN OTHERS THEN
    -- -942: table did not exist yet
    IF SQLCODE <> -942 THEN RAISE; END IF;
END;
/

CREATE TABLE permit_status_transition (
  from_status  VARCHAR2(20) CONSTRAINT nn_pst_from_status NOT NULL,
  to_status    VARCHAR2(20) CONSTRAINT nn_pst_to_status NOT NULL,
  CONSTRAINT pk_permit_status_transition PRIMARY KEY (from_status, to_status) USING INDEX TABLESPACE eventpulse_idx,
  CONSTRAINT fk_pst_from_permit_status FOREIGN KEY (from_status) REFERENCES permit_status (status_code),
  CONSTRAINT fk_pst_to_permit_status   FOREIGN KEY (to_status)   REFERENCES permit_status (status_code),
  CONSTRAINT ck_pst_different CHECK (from_status <> to_status)
) TABLESPACE eventpulse_data;

COMMENT ON TABLE permit_status_transition IS 'Allowed reservation status changes (from -> to)';

INSERT INTO permit_status_transition (from_status, to_status)
SELECT 'TENTATIVE', COLUMN_VALUE FROM TABLE(sys.odcivarchar2list('ON_HOLD','WAITING_DECISION','APPROVED','STAGE_DENIED','DENIED','CANCELLED')) UNION ALL
SELECT 'ON_HOLD', COLUMN_VALUE FROM TABLE(sys.odcivarchar2list('TENTATIVE','WAITING_DECISION','APPROVED','DENIED','CANCELLED')) UNION ALL
SELECT 'WAITING_DECISION', COLUMN_VALUE FROM TABLE(sys.odcivarchar2list('APPROVED','STAGE_DENIED','DENIED','CANCELLED')) UNION ALL
SELECT 'STAGE_DENIED', COLUMN_VALUE FROM TABLE(sys.odcivarchar2list('TENTATIVE','DENIED','CANCELLED')) UNION ALL
SELECT 'APPROVED', COLUMN_VALUE FROM TABLE(sys.odcivarchar2list('COMPLETED','CANCELLED'));
-- COMPLETED, DENIED and CANCELLED are final: no row starts from them.
COMMIT;

SELECT from_status, LISTAGG(to_status, ', ') WITHIN GROUP (ORDER BY to_status) AS may_change_to
  FROM permit_status_transition GROUP BY from_status ORDER BY from_status;
