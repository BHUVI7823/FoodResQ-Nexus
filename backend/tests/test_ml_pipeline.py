import numpy as np
import pandas as pd
import pytest

from app.ml.dataset_generator import generate_synthetic_dataset
from app.ml.demand_pipeline import train_and_evaluate_demand_models
from app.ml.preprocessing import (
    chronological_split,
    clean_and_engineer_features,
    load_dataset,
    validate_dataset,
)
from app.ml.surplus_pipeline import train_and_evaluate_surplus_models


def test_dataset_generation_is_reproducible(tmp_path):
    p1 = tmp_path / "d1.csv"
    p2 = tmp_path / "d2.csv"
    df1 = generate_synthetic_dataset(output_path=p1, num_days=30, seed=42)
    df2 = generate_synthetic_dataset(output_path=p2, num_days=30, seed=42)

    assert len(df1) == 30 * 4 * 4 * 5  # 30 days * 4 loc * 4 org * 5 cat
    assert df1.equals(df2)
    assert df1["is_synthetic"].all()


def test_dataset_validation_rejects_invalid_data(tmp_path):
    with pytest.raises(ValueError):
        validate_dataset(pd.DataFrame())

    p = tmp_path / "valid.csv"
    df = generate_synthetic_dataset(output_path=p, num_days=10, seed=42)
    loaded = load_dataset(p)
    assert len(loaded) == len(df)

    bad_neg = loaded.copy()
    bad_neg.loc[0, "available_inventory_kg"] = -5.0
    with pytest.raises(ValueError):
        validate_dataset(bad_neg)

    bad_col = loaded.drop(columns=["surplus_kg"])
    with pytest.raises(ValueError):
        validate_dataset(bad_col)


def test_preprocessing_and_chronological_split(tmp_path):
    p = tmp_path / "data.csv"
    df = generate_synthetic_dataset(output_path=p, num_days=40, seed=42)

    # Inject duplicate row and missing value
    dup = df.iloc[[0]].copy()
    dirty = pd.concat([df, dup], ignore_index=True)
    dirty.loc[5, "available_inventory_kg"] = np.nan

    cleaned = clean_and_engineer_features(dirty)
    assert len(cleaned) == len(df)
    assert not cleaned["available_inventory_kg"].isna().any()
    for col in ("day_of_week", "month", "is_weekend", "lag_1d_demand_kg", "rolling_7d_demand_kg"):
        assert col in cleaned.columns

    train_df, val_df, test_df = chronological_split(cleaned)
    assert train_df["date"].max() < val_df["date"].min()
    assert val_df["date"].max() < test_df["date"].min()
    assert len(train_df) + len(val_df) + len(test_df) == len(cleaned)


def test_demand_and_surplus_training_pipelines(tmp_path):
    data_path = tmp_path / "ml_data.csv"
    generate_synthetic_dataset(output_path=data_path, num_days=90, seed=42)

    demand_model_path = tmp_path / "demand.joblib"
    demand_report = train_and_evaluate_demand_models(
        data_path=data_path, save_path=demand_model_path
    )
    assert demand_model_path.exists()
    assert demand_report["best_model"] in ("ridge", "random_forest")
    assert (
        demand_report["validation_metrics"][demand_report["best_model"]]["mae"]
        < demand_report["validation_metrics"]["dummy_mean"]["mae"]
    )

    surplus_model_path = tmp_path / "surplus.joblib"
    surplus_report = train_and_evaluate_surplus_models(
        data_path=data_path, save_path=surplus_model_path
    )
    assert surplus_model_path.exists()
    assert surplus_report["best_model"] in ("ridge", "random_forest")
    assert (
        surplus_report["validation_metrics"][surplus_report["best_model"]]["mae"]
        < surplus_report["validation_metrics"]["dummy_mean"]["mae"]
    )
