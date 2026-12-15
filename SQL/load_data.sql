-- ==========================================================
-- 02_load_data.sql
-- Populate Dimensions and Fact Table from Staging
-- ==========================================================

-- 1. Load DIM_CARDHOLDER (Deduplicated by cc_num)
INSERT INTO DIM_CARDHOLDER (cc_num, first_name, last_name, gender, city, state, city_pop, job, dob)
SELECT cc_num,
       MAX(first_name),
       MAX(last_name),
       MAX(gender),
       MAX(city),
       MAX(state),
       MAX(city_pop),
       MAX(job),
       TO_DATE(MAX(dob), 'YYYY-MM-DD')
FROM STG_TRANSACTIONS
GROUP BY cc_num;

-- 2. Load DIM_MERCHANT (Unique merchant + category pairs)
INSERT INTO DIM_MERCHANT (merchant, category, merch_lat, merch_long)
SELECT merchant,
       category,
       AVG(merch_lat),
       AVG(merch_long)
FROM STG_TRANSACTIONS
GROUP BY merchant, category;

-- 3. Load DIM_TIME
INSERT INTO DIM_TIME (time_key, trans_date, trans_hour, day_of_week, is_weekend, is_midnight_edge)
SELECT DISTINCT
       TO_CHAR(TO_TIMESTAMP(trans_date_trans_time, 'YYYY-MM-DD HH24:MI:SS'), 'YYYYMMDDHH24') AS time_key,
       TO_DATE(trans_date, 'YYYY-MM-DD') AS trans_date,
       trans_hour,
       TRIM(TO_CHAR(TO_DATE(trans_date, 'YYYY-MM-DD'), 'DAY')) AS day_of_week,
       CASE WHEN TO_CHAR(TO_DATE(trans_date, 'YYYY-MM-DD'), 'DY', 'NLS_DATE_LANGUAGE=ENGLISH') IN ('SAT', 'SUN') THEN 1 ELSE 0 END AS is_weekend,
       MAX(is_midnight_edge)
FROM STG_TRANSACTIONS
GROUP BY TO_CHAR(TO_TIMESTAMP(trans_date_trans_time, 'YYYY-MM-DD HH24:MI:SS'), 'YYYYMMDDHH24'),
         TO_DATE(trans_date, 'YYYY-MM-DD'),
         trans_hour;

-- 4. Load FACT_TRANSACTIONS
INSERT INTO FACT_TRANSACTIONS (
    trans_num, cc_num, merchant_id, time_key, trans_timestamp,
    amt, amt_zscore, mins_since_prev,
    rule_high_amt_outlier, rule_latenight_spike, rule_rapid_velocity,
    python_fraud_flag, is_fraud
)
SELECT s.trans_num,
       s.cc_num,
       m.merchant_id,
       TO_CHAR(TO_TIMESTAMP(s.trans_date_trans_time, 'YYYY-MM-DD HH24:MI:SS'), 'YYYYMMDDHH24') AS time_key,
       TO_TIMESTAMP(s.trans_date_trans_time, 'YYYY-MM-DD HH24:MI:SS') AS trans_timestamp,
       s.amt,
       s.amt_zscore,
       s.mins_since_prev,
       s.rule_high_amt_outlier,
       s.rule_latenight_spike,
       s.rule_rapid_velocity,
       s.python_fraud_flag,
       s.is_fraud
FROM STG_TRANSACTIONS s
JOIN DIM_MERCHANT m
  ON s.merchant = m.merchant AND s.category = m.category;

COMMIT;

-- Row Count Reconciliation Check
SELECT 'STG_TRANSACTIONS' AS table_name, COUNT(*) AS row_count FROM STG_TRANSACTIONS
UNION ALL
SELECT 'FACT_TRANSACTIONS', COUNT(*) FROM FACT_TRANSACTIONS
UNION ALL
SELECT 'DIM_CARDHOLDER', COUNT(*) FROM DIM_CARDHOLDER
UNION ALL
SELECT 'DIM_MERCHANT', COUNT(*) FROM DIM_MERCHANT
UNION ALL
SELECT 'DIM_TIME', COUNT(*) FROM DIM_TIME;