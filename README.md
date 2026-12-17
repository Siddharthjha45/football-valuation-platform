# European Football Player Valuation & Talent Analytics

An end-to-end **SQL → Python → Machine Learning** data pipeline that extracts historical player-season records from a relational MySQL database (`football_valuation`), benchmarks regression models with chronological validation, and quantifies how domain context reduces market-value prediction error across Europe's Big 5 leagues (**2021–2025**).

## Pipeline Architecture & Engineering Highlights

```text
MySQL (football_valuation)
  ├── appearances, games, player_valuations, players
  ▼
sql/02_feature_extraction.sql  (10-CTE transformation layer)
  ├── Season alignment (July–June calendar) & deduplication (ROW_NUMBER)
  ├── Match-level primary club resolution (avoids current-club leakage)
  ├── UEFA competition aggregation (CL, EL, UCOL minutes & G+A)
  ├── Lagged club strength (season - 1 average/total squad value)
  └── Prior valuation history (LAG & rolling prior MAX)
  ▼
Python / Jupyter (SQLAlchemy + Pandas + Scikit-learn + XGBoost)
  ├── Data quality audit & position-wise median imputation
  ├── Time-based split: 2021–2024 train (6,372) | 2025 test (1,585)
  ├── Train-only preprocessing Pipeline (StandardScaler + OneHotEncoder)
  └── 3-stage ablation study & residual-based scouting export
  ▼
notebooks/outputs/
  ├── model_diagnostics.png
  └── 2025_valuation_predictions.csv (1,585 rows)
```

### Data Quality & Leakage-Prevention Controls
* **Composite-key joins:** Joined tables on `(player_id, season)` (and `(player_id, season, competition_id)` for primary club) to prevent row multiplication / join fan-out.
* **Valuation deduplication:** Resolved multiple mid-season Transfermarkt updates using `ROW_NUMBER() OVER (PARTITION BY player_id, season ORDER BY date DESC)`.
* **Historical club integrity:** Used `appearances.player_club_id` instead of snapshot fields in `players` (`current_club_id`, `highest_market_value_in_eur`, `international_caps`) to avoid future-to-past leakage.
* **Lagged club & player features:** Computed club squad strength strictly from `season - 1` (minimum 450 minutes played) and player history via `LAG()` / `ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING`.
* **Train-only imputation:** Imputed missing heights by position median and handled newly promoted clubs / first-year valued players using **training-set** league quantiles (20th / 25th percentile) rather than full-dataset statistics.
* **Cohort sizing:** Extracted **7,958** regular-contributor records (`>= 900` domestic Big-5 minutes); retained **7,957** rows with `0` remaining nulls after cleaning (`2021`: 1,626 | `2022`: 1,630 | `2023`: 1,609 | `2024`: 1,507 | `2025`: 1,585).

## Key EDA Findings
* **Premier League valuation premium:** Median valuation by league across 2021–2025 regulars:

| League (`competition_id`) | Player-Seasons | Median (€M) | Mean (€M) |
| :--- | :---: | :---: | :---: |
| `GB1` (Premier League) | 1,665 | €20.0M | €27.00M |
| `L1` (Bundesliga) | 1,402 | €7.0M | €13.60M |
| `IT1` (Serie A) | 1,678 | €7.0M | €12.57M |
| `FR1` (Ligue 1) | 1,499 | €7.0M | €11.42M |
| `ES1` (La Liga) | 1,713 | €6.0M | €13.29M |

* **Heavy right skew:** Raw market values span up to ~€200M; modeling `np.log1p(market_value_in_eur)` reshaped the target closer to normal and prevented superstar outliers from dominating the loss function. Predictions are inverse-transformed back to Euros with `np.expm1()`.
* **Age & survivorship effect:** Median valuation peaks around **€18M** for 18–19-year-old regulars (only elite prospects earn 900+ Big-5 minutes at that age) and drops steeply after age 24 (down to ~**€4M** by age 30).

## Modeling & Validation (Unseen 2025 Season)

### 1. Baseline Algorithm Benchmark (Stats-Only v1)
Trained on **2021–2024 (6,372 rows)**, evaluated on **2025 (1,585 rows)** inside a leak-free Scikit-learn `Pipeline`:

| Model | Train MAE (€M) | Test MAE (€M) | Test RMSE (€M) | Test $R^2$ (EUR) | Test $R^2$ (Log) |
| :--- | :---: | :---: | :---: | :---: | :---: |
| Linear Regression (Ridge) | €7.74M | €8.63M | €16.14M | 0.442 | 0.615 |
| Random Forest | €5.89M | €8.70M | €16.39M | 0.425 | 0.615 |
| **XGBoost (Selected)** | **€5.83M** | **€8.30M** | **€15.42M** | **0.491** | **0.657** |

Random Forest overfit the training split and trailed Ridge on unseen 2025 data; XGBoost generalized best across all metrics.

### 2. Ablation Study: Fixing Context Blindness (XGBoost, 2025 Test Set)
Residual inspection on the baseline model showed elite PSG/Barcelona/Real Madrid midfielders being severely undervalued (e.g., João Neves at €20.49M) because domestic league counting stats ignored club prestige, Champions League minutes, and prior market trajectory. Adding those historical features sequentially produced:

| Experiment | Features Added | Test MAE (€M) | Test RMSE (€M) | Test $R^2$ (EUR) | Test $R^2$ (Log) |
| :--- | :--- | :---: | :---: | :---: | :---: |
| **1. Baseline** | Domestic stats, age, position, league | €8.22M | €15.25M | 0.502 | 0.660 |
| **2. Model A (Context Scouting)** | + UEFA (`CL`/`EL`/`UCOL`) & lagged club tier | €5.01M | €8.89M | 0.831 | 0.848 |
| **3. Model B (Full Forecast)** | + `LAG()` prior value & prior peak value | **€3.86M** | **€6.96M** | **0.896** | **0.917** |

* **Model A** cuts Test MAE by **~39%** (`€8.22M → €5.01M`) without looking at a player's prior valuation—making it better suited for intrinsic **undervalued-talent scouting** (`scouting_gap_m = pred_A_m - actual_m`).
* **Model B** cuts Test MAE by **~53%** (`€8.22M → €3.86M`) and reaches **0.896** raw Euro $R^2$ for realistic **market-value forecasting**.

![Model Diagnostics](notebooks/outputs/model_diagnostics.png)

### 3. Star Sanity Check (2025, Values in €M)

| Player | Age | League | Mins | CL Mins | Prev | Actual | Baseline | Model A | Model B |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| Pedri | 22 | ES1 | 2,110 | 695 | €140.0M | €150.0M | €35.61M | €83.02M | €115.02M |
| João Neves | 20 | FR1 | 1,286 | 1,024 | €80.0M | €140.0M | €20.49M | €66.23M | €84.05M |
| Vitinha (PSG) | 25 | FR1 | 2,121 | 1,440 | €80.0M | €140.0M | €38.91M | €67.49M | €88.50M |
| Khvicha Kvaratskhelia | 24 | FR1 | 1,482 | 1,057 | €90.0M | €140.0M | €15.65M | €68.05M | €97.01M |
| Jude Bellingham | 22 | ES1 | 1,918 | 607 | €180.0M | €130.0M | €29.34M | €75.57M | €103.22M |
| Afonso Moreira | 20 | FR1 | 1,719 | 0 | €0.4M | €20.0M | €47.93M | €24.33M | €20.60M |
| Carlos Espí | 19 | ES1 | 1,339 | 0 | €2.0M | €20.0M | €31.22M | €17.84M | €17.30M |
| Vitinha (Genoa) | 25 | IT1 | 2,242 | 0 | €8.0M | €8.0M | €8.02M | €8.97M | €7.24M |

*The pipeline cleanly separates PSG's Vitinha (€88.50M Model B) from Genoa's Vitinha (€7.24M Model B) using player IDs and club context, and tracks Bellingham's year-over-year correction downward from €180M.*

## How to Run Locally
1. Load the Transfermarkt-style relational tables (`appearances`, `games`, `player_valuations`, `players`) into a local MySQL database named `football_valuation`.
2. Install Python dependencies:
   ```bash
   pip install -r requirements.txt
   ```
3. Set your MySQL password as an environment variable (PowerShell example):
   ```powershell
   $env:MYSQL_PASSWORD="your_mysql_password"
   ```
4. Execute `sql/02_feature_extraction.sql` via the Jupyter notebook to reproduce EDA, ablation metrics, player lookup helpers, `outputs/model_diagnostics.png`, and `outputs/2025_valuation_predictions.csv`.

## Limitations & Scaling Path
* **Proxy target:** Listed Transfermarkt values reflect crowd/moderator consensus rather than actual transfer fees paid; sharp single-season breakouts (e.g., João Neves jumping from €80M to €140M) remain difficult to capture without contract length, trophy context, or news signals.
* **Omitted tactical metrics:** Box-score counting stats miss progressive passes, ball retention, and defensive value for deep-lying midfielders.
* **Production scaling:** To scale beyond ~8K player-seasons into hundreds of millions of match events, move transformations into a cloud warehouse (e.g., Snowflake ELT with columnar Parquet storage), add incremental date-partitioned loads and automated row-count/null checks, and orchestrate runs with scheduled Tasks or Airflow.