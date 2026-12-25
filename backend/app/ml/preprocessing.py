"""
Data loading, validation, cleaning, feature engineering, and chronological splitting.

All time-dependent lag/rolling features use .shift(1) per series to prevent
data leakage, and chronological splitting is enforced for train/val/test sets.
"""

from pathlib import Path
import numpy as np
import pandas as pd
from sklearn.compose import ColumnTransformer
from sklearn.impute import SimpleImputer
from sklearn.pipeline import Pipeline
from sklearn.preprocessing import OneHotEncoder, StandardScaler

REQUIRED_COLUMNS = {
    "date",
    "location",
    "org_type",
    "food_category",
    "season",
    "available_inventory_kg",
    "historical_avg_sales_kg",
    "previous_requests_kg",
    "previous_surplus_kg",
    "actual_sales_kg",
    "actual_demand_kg",
    "surplus_kg",
}

NUMERIC_NON_NEGATIVE_COLS = [
    "available_inventory_kg",
    "historical_avg_sales_kg",
    "previous_requests_kg",
    "previous_surplus_kg",
    "actual_sales_kg",
    "actual_demand_kg",
    "surplus_kg",
]


def load_dataset(csv_path: Path) -> pd.DataFrame:
    """Load dataset CSV and validate required columns exist."""
    if not csv_path.exists():
        raise FileNotFoundError(f"Dataset not found at {csv_path}")
    df = pd.read_csv(csv_path)
    validate_dataset(df)
    return df


def validate_dataset(df: pd.DataFrame) -> None:
    """Validate schema, non-emptiness, and basic numeric constraints."""
    if df.empty:
        raise ValueError("Dataset is empty")
    missing_cols = REQUIRED_COLUMNS - set(df.columns)
    if missing_cols:
        raise ValueError(f"Missing required columns: {sorted(missing_cols)}")
    for col in NUMERIC_NON_NEGATIVE_COLS:
        if (df[col].dropna() < 0).any():
            raise ValueError(f"Column '{col}' contains negative values")


def clean_and_engineer_features(df: pd.DataFrame) -> pd.DataFrame:
    """
    Remove duplicates, handle missing values, clip extreme numeric outliers,
    extract calendar features, and build leakage-safe lag features.
    """
    cleaned = df.copy()
    cleaned["date"] = pd.to_datetime(cleaned["date"], errors="coerce")
    cleaned = cleaned.dropna(subset=["date", "location", "org_type", "food_category"])

    # Drop exact duplicate series-date rows
    cleaned = cleaned.drop_duplicates(
        subset=["date", "location", "org_type", "food_category"], keep="last"
    )

    # Sort chronologically within each series before computing lag features
    cleaned = cleaned.sort_values(
        ["location", "org_type", "food_category", "date"]
    ).reset_index(drop=True)

    # Impute any missing numeric values with series median, fallback global median
    for col in NUMERIC_NON_NEGATIVE_COLS:
        if cleaned[col].isna().any():
            cleaned[col] = cleaned.groupby(["org_type", "food_category"])[col].transform(
                lambda s: s.fillna(s.median())
            )
            cleaned[col] = cleaned[col].fillna(cleaned[col].median())

    # Clip extreme outliers at 99.5th percentile to stabilize regression
    for col in NUMERIC_NON_NEGATIVE_COLS:
        upper = float(cleaned[col].quantile(0.995))
        if upper > 0:
            cleaned[col] = cleaned[col].clip(lower=0.0, upper=upper)

    # Calendar / time features
    cleaned["day_of_week"] = cleaned["date"].dt.day_of_week
    cleaned["month"] = cleaned["date"].dt.month
    cleaned["is_weekend"] = (cleaned["day_of_week"] >= 5).astype(int)

    # Leakage-safe lagged & rolling features (strictly prior days via shift(1))
    group_cols = ["location", "org_type", "food_category"]
    cleaned["lag_1d_demand_kg"] = (
        cleaned.groupby(group_cols)["actual_demand_kg"].shift(1).fillna(cleaned["historical_avg_sales_kg"])
    )
    cleaned["rolling_7d_demand_kg"] = (
        cleaned.groupby(group_cols)["actual_demand_kg"]
        .transform(lambda s: s.shift(1).rolling(window=7, min_periods=1).mean())
        .fillna(cleaned["historical_avg_sales_kg"])
    )
    cleaned["inventory_to_expected_ratio"] = np.where(
        cleaned["rolling_7d_demand_kg"] > 0,
        cleaned["available_inventory_kg"] / cleaned["rolling_7d_demand_kg"],
        1.0,
    )

    # Re-sort globally by date so chronological splitting works across all series
    return cleaned.sort_values(["date", "location", "org_type", "food_category"]).reset_index(drop=True)


def chronological_split(
    df: pd.DataFrame,
    train_frac: float = 0.70,
    val_frac: float = 0.15,
) -> tuple[pd.DataFrame, pd.DataFrame, pd.DataFrame]:
    """
    Split dataset strictly by unique sorted dates into train / val / test.
    Prevents temporal leakage across the same date across different locations.
    """
    if not (0 < train_frac < 1 and 0 < val_frac < 1 and train_frac + val_frac < 1):
        raise ValueError("Invalid split fractions")

    unique_dates = np.sort(df["date"].unique())
    n_dates = len(unique_dates)
    if n_dates < 3:
        raise ValueError("Need at least 3 distinct dates for train/val/test split")

    train_end = max(1, int(n_dates * train_frac))
    val_end = max(train_end + 1, int(n_dates * (train_frac + val_frac)))

    train_dates = set(unique_dates[:train_end])
    val_dates = set(unique_dates[train_end:val_end])
    test_dates = set(unique_dates[val_end:])

    train_df = df[df["date"].isin(train_dates)].copy()
    val_df = df[df["date"].isin(val_dates)].copy()
    test_df = df[df["date"].isin(test_dates)].copy()

    return train_df, val_df, test_df


def build_preprocessor(numeric_features: list[str], categorical_features: list[str]) -> ColumnTransformer:
    """Create a Scikit-learn ColumnTransformer safe against unseen categories."""
    numeric_transformer = Pipeline(
        steps=[
            ("imputer", SimpleImputer(strategy="median")),
            ("scaler", StandardScaler()),
        ]
    )
    categorical_transformer = Pipeline(
        steps=[
            ("imputer", SimpleImputer(strategy="most_frequent")),
            ("encoder", OneHotEncoder(handle_unknown="ignore")),
        ]
    )
    return ColumnTransformer(
        transformers=[
            ("num", numeric_transformer, numeric_features),
            ("cat", categorical_transformer, categorical_features),
        ]
    )
