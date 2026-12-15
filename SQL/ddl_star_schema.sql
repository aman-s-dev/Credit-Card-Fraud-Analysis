-- ==========================================================
-- 01_ddl_star_schema.sql
-- Star Schema & Staging Table for Credit Card Fraud Analysis
-- ==========================================================

-- Clean up existing tables if re-running
BEGIN
   EXECUTE IMMEDIATE 'DROP TABLE FACT_TRANSACTIONS CASCADE CONSTRAINTS';
   EXECUTE IMMEDIATE 'DROP TABLE DIM_CARDHOLDER CASCADE CONSTRAINTS';
   EXECUTE IMMEDIATE 'DROP TABLE DIM_MERCHANT CASCADE CONSTRAINTS';
   EXECUTE IMMEDIATE 'DROP TABLE DIM_TIME CASCADE CONSTRAINTS';
   EXECUTE IMMEDIATE 'DROP TABLE STG_TRANSACTIONS CASCADE CONSTRAINTS';
EXCEPTION
   WHEN OTHERS THEN NULL;
END;
/

-- 1. Staging Table (Matches cleaned_transactions.csv from Python)
CREATE TABLE STG_TRANSACTIONS (
    trans_num              VARCHAR2(64) PRIMARY KEY,
    cc_num                 NUMBER(20),
    trans_date_trans_time  VARCHAR2(30),
    trans_date             VARCHAR2(15),
    trans_hour             NUMBER(2),
    merchant               VARCHAR2(150),
    category               VARCHAR2(60),
    amt                    NUMBER(12, 2),
    first_name             VARCHAR2(60),
    last_name              VARCHAR2(60),
    gender                 VARCHAR2(5),
    city                   VARCHAR2(80),
    state                  VARCHAR2(10),
    lat                    NUMBER(10, 6),
    long_val               NUMBER(10, 6),
    city_pop               NUMBER(12),
    job                    VARCHAR2(120),
    dob                    VARCHAR2(15),
    merch_lat              NUMBER(10, 6),
    merch_long             NUMBER(10, 6),
    is_midnight_edge       NUMBER(1),
    amt_zscore             NUMBER(10, 4),
    mins_since_prev        NUMBER(12, 2),
    rule_high_amt_outlier  NUMBER(1),
    rule_latenight_spike   NUMBER(1),
    rule_rapid_velocity    NUMBER(1),
    python_fraud_flag      NUMBER(1),
    is_fraud               NUMBER(1)
);

-- 2. Dimension Table: Cardholder
CREATE TABLE DIM_CARDHOLDER (
    cc_num      NUMBER(20) PRIMARY KEY,
    first_name  VARCHAR2(60),
    last_name   VARCHAR2(60),
    gender      VARCHAR2(5),
    city        VARCHAR2(80),
    state       VARCHAR2(10),
    city_pop    NUMBER(12),
    job         VARCHAR2(120),
    dob         DATE
);

-- 3. Dimension Table: Merchant
CREATE TABLE DIM_MERCHANT (
    merchant_id NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    merchant    VARCHAR2(150),
    category    VARCHAR2(60),
    merch_lat   NUMBER(10, 6),
    merch_long  NUMBER(10, 6),
    CONSTRAINT uq_merchant UNIQUE (merchant, category)
);

-- 4. Dimension Table: Time
CREATE TABLE DIM_TIME (
    time_key         VARCHAR2(20) PRIMARY KEY, -- Format: YYYYMMDDHH24
    trans_date       DATE,
    trans_hour       NUMBER(2),
    day_of_week      VARCHAR2(15),
    is_weekend       NUMBER(1),
    is_midnight_edge NUMBER(1)
);

-- 5. Fact Table: Transactions
CREATE TABLE FACT_TRANSACTIONS (
    trans_num              VARCHAR2(64) PRIMARY KEY,
    cc_num                 NUMBER(20) REFERENCES DIM_CARDHOLDER(cc_num),
    merchant_id            NUMBER REFERENCES DIM_MERCHANT(merchant_id),
    time_key               VARCHAR2(20) REFERENCES DIM_TIME(time_key),
    trans_timestamp        TIMESTAMP,
    amt                    NUMBER(12, 2),
    amt_zscore             NUMBER(10, 4),
    mins_since_prev        NUMBER(12, 2),
    rule_high_amt_outlier  NUMBER(1),
    rule_latenight_spike   NUMBER(1),
    rule_rapid_velocity    NUMBER(1),
    python_fraud_flag      NUMBER(1),
    is_fraud               NUMBER(1)
);

-- Index on cc_num and timestamp to make SQL window function velocity checks super fast
CREATE INDEX idx_fact_cc_time ON FACT_TRANSACTIONS(cc_num, trans_timestamp);