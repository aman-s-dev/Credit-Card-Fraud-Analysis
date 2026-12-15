-- ==========================================================
-- 03_fraud_velocity_views.sql
-- SQL Window Function Velocity Checks & Power BI View
-- ==========================================================

-- 1. Create Analytical View with SQL Window Function Velocity Rules
CREATE OR REPLACE VIEW VW_FRAUD_ANALYSIS AS
WITH Velocity_Metrics AS (
    SELECT
        f.trans_num,
        f.cc_num,
        c.first_name || ' ' || c.last_name AS cardholder_name,
        c.city AS cardholder_city,
        c.state AS cardholder_state,
        m.merchant,
        m.category,
        t.trans_date,
        t.trans_hour,
        t.day_of_week,
        t.is_midnight_edge,
        f.trans_timestamp,
        f.amt,
        f.amt_zscore,
        -- SQL Window Function 1: Count transactions on the same card within rolling 15-minute window
        COUNT(*) OVER (
            PARTITION BY f.cc_num
            ORDER BY f.trans_timestamp
            RANGE BETWEEN INTERVAL '15' MINUTE PRECEDING AND CURRENT ROW
        ) AS txns_in_15min,
        -- SQL Window Function 2: Sum spend on the same card within rolling 1-hour window
        SUM(f.amt) OVER (
            PARTITION BY f.cc_num
            ORDER BY f.trans_timestamp
            RANGE BETWEEN INTERVAL '1' HOUR PRECEDING AND CURRENT ROW
        ) AS spend_in_1hr,
        -- SQL Window Function 3: Cardholder's running average transaction amount
        AVG(f.amt) OVER (
            PARTITION BY f.cc_num
            ORDER BY f.trans_timestamp
            ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING
        ) AS cardholder_hist_avg,
        f.rule_high_amt_outlier,
        f.rule_latenight_spike,
        f.rule_rapid_velocity,
        f.python_fraud_flag,
        f.is_fraud
    FROM FACT_TRANSACTIONS f
    JOIN DIM_CARDHOLDER c ON f.cc_num = c.cc_num
    JOIN DIM_MERCHANT m   ON f.merchant_id = m.merchant_id
    JOIN DIM_TIME t       ON f.time_key = t.time_key
)
SELECT
    v.*,
    -- SQL Velocity Flag: >= 3 transactions in 15 mins OR rolling 1-hr spend > $1,000
    CASE
        WHEN v.txns_in_15min >= 3 OR v.spend_in_1hr > 1000 THEN 1
        ELSE 0
    END AS sql_velocity_flag,
    -- Master Combined Flag (Python Rules OR SQL Window Velocity Rule)
    CASE
        WHEN v.python_fraud_flag = 1 OR v.txns_in_15min >= 3 OR v.spend_in_1hr > 1000 THEN 1
        ELSE 0
    END AS final_fraud_flag
FROM Velocity_Metrics v;

-- 2. Verification Query: Precision & Recall Comparison (SQL + Python Rules vs Labelled Fraud)
SELECT
    COUNT(*) AS total_transactions,
    SUM(is_fraud) AS actual_fraud_count,
    SUM(final_fraud_flag) AS total_flagged_count,
    SUM(CASE WHEN final_fraud_flag = 1 AND is_fraud = 1 THEN 1 ELSE 0 END) AS true_positives,
    SUM(CASE WHEN final_fraud_flag = 1 AND is_fraud = 0 THEN 1 ELSE 0 END) AS false_positives,
    SUM(CASE WHEN final_fraud_flag = 0 AND is_fraud = 1 THEN 1 ELSE 0 END) AS false_negatives,
    ROUND(
        SUM(CASE WHEN final_fraud_flag = 1 AND is_fraud = 1 THEN 1 ELSE 0 END) * 100.0 /
        NULLIF(SUM(final_fraud_flag), 0), 2
    ) AS precision_pct,
    ROUND(
        SUM(CASE WHEN final_fraud_flag = 1 AND is_fraud = 1 THEN 1 ELSE 0 END) * 100.0 /
        NULLIF(SUM(is_fraud), 0), 2
    ) AS recall_pct
FROM VW_FRAUD_ANALYSIS;

-- 3. Verification Query: Fraud Breakdown by Merchant Category
SELECT
    category,
    COUNT(*) AS total_txns,
    SUM(is_fraud) AS actual_frauds,
    SUM(final_fraud_flag) AS flagged_txns,
    ROUND(SUM(is_fraud) * 100.0 / COUNT(*), 3) AS actual_fraud_rate_pct
FROM VW_FRAUD_ANALYSIS
GROUP BY category
ORDER BY actual_frauds DESC;