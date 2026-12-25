"""
Food Demand Forecasting ML pipeline.

Compares baseline models (DummyRegressor, Ridge) against RandomForestRegressor
using chronological splits and reports MAE, RMSE, MAPE, and R2.
"""

from pathlib import Path
import joblib
import numpy as np
import pandas as pd
from sklearn.dummy import DummyRegressor
from sklearn.ensemble import RandomForestRegressor
from sklearn.linear_model import Ridge
from sklearn.metrics import mean_absolute_error, mean_squared_error, r2_score
from sklearn.pipeline import Pipeline

from app.ml.dataset_generator import DEFAULT_DATA_PATH, generate_synthetic_dataset
from app.ml.preprocessing import (
    build_preprocessor,
    chronological_split,
    clean_and_engineer_features,
    load_dataset,
)

DEMAND_MODEL_PATH = Path(__file__).parent / "saved_models" / "demand_model.joblib"

DEMAND_NUMERIC_FEATURES = [
    "historical_avg_sales_kg",
    "previous_requests_kg",
    "lag_1d_demand_kg",
    "rolling_7d_demand_kg",
    "day_of_week",
    "month",
    "is_weekend",
]

DEMAND_CATEGORICAL_FEATURES = ["location", "org_type", "food_category", "season"]
DEMAND_TARGET = "actual_demand_kg"


def evaluate_regression(y_true: np.ndarray, y_pred: np.ndarray) -> dict[str, float]:
    """Compute MAE, RMSE, R2, and safe MAPE (over non-zero targets)."""
    mae = float(mean_absolute_error(y_true, y_pred))
    rmse = float(np.sqrt(mean_squared_error(y_true, y_pred)))
    r2 = float(r2_score(y_true, y_pred))
    non_zero = y_true > 1e-6
    mape = (
        float(np.mean(np.abs((y_true[non_zero] - y_pred[non_zero]) / y_true[non_zero])) * 100.0)
        if np.any(non_zero)
        else 0.0
    )
    return {
        "mae": round(mae, 4),
        "rmse": round(rmse, 4),
        "mape_pct": round(mape, 4),
        "r2": round(r2, 4),
    }


def train_and_evaluate_demand_models(
    data_path: Path = DEFAULT_DATA_PATH,
    save_path: Path = DEMAND_MODEL_PATH,
) -> dict:
    """Train baseline and RandomForest demand models and return evaluation report."""
    if not data_path.exists():
        generate_synthetic_dataset(output_path=data_path)

    raw_df = load_dataset(data_path)
    df = clean_and_engineer_features(raw_df)
    train_df, val_df, test_df = chronological_split(df)

    features = DEMAND_NUMERIC_FEATURES + DEMAND_CATEGORICAL_FEATURES
    X_train, y_train = train_df[features], train_df[DEMAND_TARGET].to_numpy()
    X_val, y_val = val_df[features], val_df[DEMAND_TARGET].to_numpy()
    X_test, y_test = test_df[features], test_df[DEMAND_TARGET].to_numpy()

    candidates = {
        "dummy_mean": DummyRegressor(strategy="mean"),
        "ridge": Ridge(alpha=1.0),
        "random_forest": RandomForestRegressor(n_estimators=80, max_depth=12, random_state=42, n_jobs=-1),
    }

    val_metrics: dict[str, dict[str, float]] = {}
    trained_pipelines: dict[str, Pipeline] = {}

    for name, estimator in candidates.items():
        pipe = Pipeline(
            steps=[
                (
                    "preprocessor",
                    build_preprocessor(DEMAND_NUMERIC_FEATURES, DEMAND_CATEGORICAL_FEATURES),
                ),
                ("model", estimator),
            ]
        )
        pipe.fit(X_train, y_train)
        preds = np.clip(pipe.predict(X_val), 0.0, None)
        val_metrics[name] = evaluate_regression(y_val, preds)
        trained_pipelines[name] = pipe

    best_name = min(val_metrics, key=lambda k: val_metrics[k]["mae"])
    best_pipe = trained_pipelines[best_name]
    test_preds = np.clip(best_pipe.predict(X_test), 0.0, None)
    test_metrics = evaluate_regression(y_test, test_preds)

    save_path.parent.mkdir(parents=True, exist_ok=True)
    joblib.dump(best_pipe, save_path)

    return {
        "best_model": best_name,
        "train_rows": len(train_df),
        "val_rows": len(val_df),
        "test_rows": len(test_df),
        "validation_metrics": val_metrics,
        "test_metrics": test_metrics,
        "model_path": str(save_path),
    }


if __name__ == "__main__":
    report = train_and_evaluate_demand_models()
    print("Demand Forecasting Report:", report)
