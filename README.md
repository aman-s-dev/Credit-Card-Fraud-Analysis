# Credit-Card-Fraud-Analysis
Data Analytics Project

# Credit Card Transaction and Fraud Pattern Analysis

An end-to-end data analytics pipeline built using **Python**, **Oracle SQL**, and **Power BI** to detect anomalous credit card activity, evaluate rule-based fraud detection precision/recall, and provide an interactive transaction investigation dashboard.

---

## 1. Problem Statement & KPI Definitions

### Problem Statement
Credit card fraud occurs within severely imbalanced transaction streams (typically <0.5% of total volume), making manual auditing impossible and naive threshold alerts prone to high false-positive rates. This project builds a multi-layered fraud detection workflow combining Python statistical outlier rules and Oracle SQL rolling time-window velocity checks, evaluated against ground-truth fraud labels and surfaced in Power BI for analyst triage.

### Key Performance Indicators (KPIs)
| KPI | Formula / Definition | Business Purpose |
| :--- | :--- | :--- |
| **Total Transactions** | `COUNT(trans_num)` | Baseline volume of processed card transactions |
| **Actual Labelled Frauds** | `SUM(is_fraud)` | Ground-truth fraudulent transactions in the dataset |
| **Flagged Transactions** | `SUM(final_fraud_flag)` | Total transactions triggered by Python or SQL rules |
| **Precision (%)** | $\frac{TP}{TP + FP} \times 100$ | Share of flagged alerts that are genuinely fraudulent |
| **Recall (%)** | $\frac{TP}{TP + FN} \times 100$ | Share of total actual frauds successfully caught |
| **Fraud Exposure Prevented ($)** | $\sum \text{amt where } \text{flag}=1 \text{ and } \text{is\_fraud}=1$ | Dollar value of confirmed fraud intercepted |

---

## 2. Architecture & Star Schema Design

The Oracle database (`FREEPDB1`) uses a **Star Schema** centered on `FACT_TRANSACTIONS` linked to three dimension tables (`DIM_CARDHOLDER`, `DIM_MERCHANT`, `DIM_TIME`), exposed to Power BI via the analytical view `VW_FRAUD_ANALYSIS`.

![Star Schema Diagram](docs/star_schema_diagram.png)

### Fraud Detection Rules Implemented
1. **Rule 1 — Category Amount Outlier (Python):** Flags transactions where the amount exceeds 3 standard deviations ($Z\text{-score} > 3.0$) above the merchant category mean.
2. **Rule 2 — Late-Night High-Value Spike (Python):** Flags transactions occurring between `00:00` and `03:59` with an amount $> \$250$.
3. **Rule 3 — Sequential Rapid Velocity (Python):** Flags consecutive transactions on the same card (`cc_num`) occurring within $\le 10$ minutes.
4. **Rule 4 — Rolling Time-Window Velocity Check (Oracle SQL):** Uses `COUNT(*) OVER (... RANGE BETWEEN INTERVAL '15' MINUTE PRECEDING AND CURRENT ROW)` and `SUM(amt) OVER (... RANGE BETWEEN INTERVAL '1' HOUR PRECEDING AND CURRENT ROW)` to flag cards with $\ge 3$ transactions in 15 minutes or $> \$1,000$ cumulative spend within 1 hour.

---

## 3. Data-Quality Report & Key Test Cases

* **Source Dataset:** Kaggle Credit Card Transactions Fraud Detection Dataset (`fraudTest.csv`, 555,719 raw records).
* **Duplicate Transactions Check:** Checked uniqueness on `trans_num`; `0` duplicate transaction IDs remained after deduplication.
* **Null & Invalid Amount Check:** Verified zero missing values across `cc_num`, `trans_date_trans_time`, `amt`, and `is_fraud`, and filtered out non-positive transaction amounts (`amt <= 0`).
* **Midnight Time Edge Cases (`23:55` – `00:05`):** Parsed exact timestamps into `TIMESTAMP` format and tagged transactions crossing midnight boundaries (`is_midnight_edge = 1`) to verify date-rollover accuracy in rolling window queries.
* **Severe Class Imbalance:** Actual fraud represents ~0.39% (`2,145` frauds vs. `553,574` legitimate transactions), demonstrating why Precision and Recall must be tracked rather than raw accuracy.

---

## 4. Insights Summary & Evaluation Results

* **Precision vs. Recall Trade-Off:** Broad statistical and velocity rules capture high-risk bursts and late-night anomalies (high sensitivity on severe spikes) while generating false positives on legitimate high-spend retail activity—highlighting the importance of combining multi-condition rules rather than single-threshold alerts.
* **Temporal Fraud Concentration:** Labelled fraud and rule triggers spike disproportionately during late-night hours (`22:00` – `03:00`), validating the late-night high-value rule.
* **High-Risk Merchant Categories:** Online shopping (`shopping_net`) and point-of-sale grocery/retail categories (`grocery_pos`, `misc_net`) account for the highest volume and dollar exposure of confirmed fraud.
* **Velocity Pattern Detection:** Oracle SQL rolling window functions (`15-minute` count and `1-hour` cumulative spend) isolate rapid card-testing bursts that single-transaction amount thresholds miss.

---

## 5. Repository Structure

```text
Credit-Card-Fraud-Analysis/
├── data/
│   └── fraudTest.csv                     # Instructions to download Kaggle dataset
├── docs/
│   └── star_schema_diagram.png           # Oracle Data Modeler Star Schema diagram
├── powerbi/
│   └── Credit_Card_Fraud_Dashboard.pbix  # Interactive 2-page Power BI report
├── python/
│   └── fraud_cleaning_and_rules.py       # Cleaning, edge-case checks, & Python fraud rules
├── sql/
│   ├── ddl_star_schema.sql               # Oracle DDL for staging, dimensions, & fact table
│   ├── load_data.sql                     # ETL load & row-count reconciliation script
│   └── fraud_velocity_views.sql          # Window function velocity checks & VW_FRAUD_ANALYSIS
├── .gitignore
└── README.md