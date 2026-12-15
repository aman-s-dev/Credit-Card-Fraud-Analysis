import os
import pandas as pd
import numpy as np

# 1. Load Data
# input_path = os.path.join("data", r"Data/fraudTest.csv")
output_dir = "data"
os.makedirs(output_dir, exist_ok=True)

print("Loading dataset...")
df = pd.read_csv(r"Data/fraudTest.csv")
initial_rows = len(df)
print(f"Initial row count: {initial_rows:,}")

# Drop unnamed index column if present
if "Unnamed: 0" in df.columns:
    df = df.drop(columns=["Unnamed: 0"])

# 2. Data Quality & Key Test Cases
# Test Case A: Duplicate Transactions
duplicates_count = df.duplicated(subset=["trans_num"]).sum()
df = df.drop_duplicates(subset=["trans_num"]).copy()

# Check missing values and invalid amounts
null_counts = df.isnull().sum().sum()
df = df.dropna(subset=["cc_num", "trans_date_trans_time", "amt", "is_fraud"])
df = df[df["amt"] > 0].copy()

# Test Case B: Midnight Time Edge Cases & Timestamp Parsing
df["trans_dt"] = pd.to_datetime(df["trans_date_trans_time"], errors="coerce")
df = df.dropna(subset=["trans_dt"]).copy()

df["trans_hour"] = df["trans_dt"].dt.hour
df["trans_minute"] = df["trans_dt"].dt.minute
df["trans_date"] = df["trans_dt"].dt.date

# Flag transactions occurring right around midnight (23:55 to 00:05)
df["is_midnight_edge"] = (
    ((df["trans_hour"] == 23) & (df["trans_minute"] >= 55)) |
    ((df["trans_hour"] == 0) & (df["trans_minute"] <= 5))
).astype(int)

# Test Case C: Imbalanced Classes Check
fraud_counts = df["is_fraud"].value_counts()
fraud_pct = (fraud_counts.get(1, 0) / len(df)) * 100

# 3. Rule-Based Fraud Detection (3 Core Python Rules)
# Sort by card number and timestamp for sequential velocity checks
df = df.sort_values(by=["cc_num", "trans_dt"]).reset_index(drop=True)

# Rule 1: High-Amount Statistical Outlier (Z-Score > 3 per Merchant Category)
cat_stats = df.groupby("category")["amt"].agg(["mean", "std"]).reset_index()
cat_stats.columns = ["category", "cat_mean", "cat_std"]
df = df.merge(cat_stats, on="category", how="left")
df["amt_zscore"] = (df["amt"] - df["cat_mean"]) / df["cat_std"].replace(0, 1)
df["rule_high_amt_outlier"] = (df["amt_zscore"] > 3.0).astype(int)

# Rule 2: Late-Night High-Value Spike (Between 12:00 AM - 4:00 AM AND Amount > $250)
df["rule_latenight_spike"] = (
    (df["trans_hour"].between(0, 3)) & (df["amt"] > 250)
).astype(int)

# Rule 3: Rapid Velocity Burst (Time since previous transaction on same card <= 10 mins)
df["prev_trans_dt"] = df.groupby("cc_num")["trans_dt"].shift(1)
df["mins_since_prev"] = (df["trans_dt"] - df["prev_trans_dt"]).dt.total_seconds() / 60.0
df["rule_rapid_velocity"] = (
    (df["mins_since_prev"].notnull()) & (df["mins_since_prev"] <= 10.0)
).astype(int)

# Combined Python Flag (1 if ANY of the 3 rules triggered)
df["python_fraud_flag"] = (
    (df["rule_high_amt_outlier"] == 1) |
    (df["rule_latenight_spike"] == 1) |
    (df["rule_rapid_velocity"] == 1)
).astype(int)

# 4. Evaluation Metrics (Precision & Recall vs Labelled Fraud)
tp = ((df["python_fraud_flag"] == 1) & (df["is_fraud"] == 1)).sum()
fp = ((df["python_fraud_flag"] == 1) & (df["is_fraud"] == 0)).sum()
fn = ((df["python_fraud_flag"] == 0) & (df["is_fraud"] == 1)).sum()
tn = ((df["python_fraud_flag"] == 0) & (df["is_fraud"] == 0)).sum()

precision = (tp / (tp + fp)) * 100 if (tp + fp) > 0 else 0
recall = (tp / (tp + fn)) * 100 if (tp + fn) > 0 else 0

# 5. Export Clean Dataset for Oracle SQL & Power BI
# Select clean, structured columns matching our Star Schema
export_cols = [
    "trans_num", "cc_num", "trans_date_trans_time", "trans_date", "trans_hour",
    "merchant", "category", "amt", "first", "last", "gender", "city", "state",
    "lat", "long", "city_pop", "job", "dob", "merch_lat", "merch_long",
    "is_midnight_edge", "amt_zscore", "mins_since_prev",
    "rule_high_amt_outlier", "rule_latenight_spike", "rule_rapid_velocity",
    "python_fraud_flag", "is_fraud"
]

clean_csv_path = os.path.join(output_dir, "cleaned_transactions.csv")
df[export_cols].to_csv(clean_csv_path, index=False)

# Print Data Quality & Evaluation Summary (Copy this into your Data Quality Report!)
print("\n" + "="*50)
print("DATA QUALITY & FRAUD RULE EVALUATION SUMMARY")
print("="*50)
print(f"Initial Rows:             {initial_rows:,}")
print(f"Duplicate Rows Removed:   {duplicates_count:,}")
print(f"Total Null Values Found:  {null_counts:,}")
print(f"Final Clean Rows:         {len(df):,}")
print(f"Midnight Edge Cases:      {df['is_midnight_edge'].sum():,} txns (23:55 - 00:05)")
print(f"Actual Labelled Fraud:    {fraud_counts.get(1, 0):,} ({fraud_pct:.3f}% - Severe Imbalance)")
print("-" * 50)
print(f"Rule 1 (High Amt Z>3):    {df['rule_high_amt_outlier'].sum():,} flagged")
print(f"Rule 2 (Late Night >$250):{df['rule_latenight_spike'].sum():,} flagged")
print(f"Rule 3 (Velocity <=10m):  {df['rule_rapid_velocity'].sum():,} flagged")
print(f"Total Flagged by Python:  {df['python_fraud_flag'].sum():,}")
print("-" * 50)
print(f"True Positives (TP):      {tp:,}")
print(f"False Positives (FP):     {fp:,}")
print(f"False Negatives (FN):     {fn:,}")
print(f"Precision:                {precision:.2f}%")
print(f"Recall:                   {recall:.2f}%")
print(f"Saved cleaned CSV to:     {clean_csv_path}")
print("="*50)