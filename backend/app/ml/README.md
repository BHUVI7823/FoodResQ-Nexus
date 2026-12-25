# FoodResQ Nexus — ML Pipeline Foundation

> **Important Note on Synthetic vs. Real-World Data**
> Because live historical sales, inventory, and donation transactions are not yet populated in the MySQL database, the models in this phase are trained and evaluated on a **reproducible synthetic dataset** (`data/synthetic_food_history.csv`, `seed=42`). Synthetic evaluation metrics measure pipeline correctness and pattern learning under simulated assumptions—they **do not** represent real-world production accuracy until retrained on verified historical donor records.

## 1. Gap Analysis vs. Existing MySQL Schema
- **Existing tables**:
  - `demand_forecasts` (`donor_id`, `item_name`, `historical_avg_sales`, `predicted_demand`, `predicted_surplus`, `forecast_date`)
  - `food_donations` (`category`, `quantity_kg`, `remaining_quantity_kg`, `prepared_at`, `expires_at`)
  - `organizations` (`org_type`, `district`, `state`, `people_served`, `capacity_kg`)
  - `recipient_requests` (`requested_kg`, `urgency_level`)
- **Missing historical fields**:
  - Daily donor inventory snapshots (`available_inventory_kg`) and daily realized consumption/sales (`actual_sales_kg`, `actual_demand_kg`, `surplus_kg`).

## 2. Dataset Description
- **File**: `backend/app/ml/data/synthetic_food_history.csv`
- **Generator**: `dataset_generator.py` (`seed=42`, `num_days=180`, 4 locations × 4 org types × 5 food categories = 14,400 daily records).
- **Locations**: `Chennai`, `Coimbatore`, `Madurai`, `Bengaluru`
- **Organization Types**: `restaurant`, `hotel`, `supermarket`, `community_kitchen`
- **Food Categories**: `cooked_meals`, `bakery`, `vegetables`, `dairy`, `grains`

## 3. Feature & Target Descriptions
- **Calendar Features**: `day_of_week` (0–6), `month` (1–12), `is_weekend` (0/1), `season`.
- **Leakage-Safe Lag Features** (strictly computed using `.shift(1)` per series):
  - `lag_1d_demand_kg`
  - `rolling_7d_demand_kg`
  - `inventory_to_expected_ratio` (`available_inventory_kg / rolling_7d_demand_kg`)
- **Targets**:
  - Demand Forecasting: `actual_demand_kg`
  - Surplus Prediction: `surplus_kg`

## 4. Preprocessing & Data-Leakage Prevention
Implemented in `preprocessing.py`:
1. Schema & non-negative validation (`validate_dataset`).
2. Duplicate removal (`date`, `location`, `org_type`, `food_category`).
3. Series-grouped median imputation and 99.5th-percentile outlier clipping.
4. **Chronological Split**: Splits strictly by unique sorted dates (`70%` train, `15%` validation, `15%` test).
5. `ColumnTransformer` (`StandardScaler` for numeric + `OneHotEncoder(handle_unknown="ignore")` for categoricals) fitted **only** on the training split.

## 5. Training Instructions
From `backend/`:
```powershell
.\venv\Scripts\python.exe -m app.ml.dataset_generator
.\venv\Scripts\python.exe -m app.ml.demand_pipeline
.\venv\Scripts\python.exe -m app.ml.surplus_pipeline
```

## 6. Known Limitations
1. Trained on synthetic data; real-world noise, weather shocks, and local holidays may differ.
2. Same-day `actual_sales_kg` is excluded from Surplus Prediction inputs to avoid leakage; surplus accuracy therefore depends on the accuracy of expected/rolling demand.
3. Predictions are strictly advisory for inventory planning and **never** indicate food safety or edibility.
