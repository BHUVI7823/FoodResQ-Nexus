"""
Synthetic historical food demand, inventory, sales, and surplus dataset generator.

NOTE: This generates SYNTHETIC data strictly for college project prototyping
and baseline ML validation because real historical donor sales/inventory logs
are not yet populated in the MySQL database.
"""

from pathlib import Path
import numpy as np
import pandas as pd

DEFAULT_DATA_PATH = Path(__file__).parent / "data" / "synthetic_food_history.csv"

LOCATIONS = ["Chennai", "Coimbatore", "Madurai", "Bengaluru"]
ORG_TYPES = ["restaurant", "hotel", "supermarket", "community_kitchen"]
FOOD_CATEGORIES = ["cooked_meals", "bakery", "vegetables", "dairy", "grains"]

_CATEGORY_BASE_DEMAND = {
    "cooked_meals": 65.0,
    "bakery": 28.0,
    "vegetables": 45.0,
    "dairy": 32.0,
    "grains": 50.0,
}

_ORG_MULTIPLIER = {
    "restaurant": 1.0,
    "hotel": 1.35,
    "supermarket": 1.5,
    "community_kitchen": 1.15,
}

_LOCATION_MULTIPLIER = {
    "Chennai": 1.25,
    "Bengaluru": 1.30,
    "Coimbatore": 0.95,
    "Madurai": 0.85,
}


def _season_for_month(month: int) -> str:
    if month in (3, 4, 5):
        return "summer"
    if month in (6, 7, 8, 9):
        return "monsoon"
    if month in (10, 11, 12):
        return "festive_post_monsoon"
    return "winter"


def generate_synthetic_dataset(
    output_path: Path = DEFAULT_DATA_PATH,
    num_days: int = 180,
    seed: int = 42,
) -> pd.DataFrame:
    """Generate a reproducible synthetic time-series dataset for ML training."""
    rng = np.random.default_rng(seed)
    dates = pd.date_range(start="2025-07-01", periods=num_days, freq="D")

    rows: list[dict] = []
    # Sample representative (location, org_type, food_category) combinations
    combos = [
        (loc, org, cat)
        for loc in LOCATIONS
        for org in ORG_TYPES
        for cat in FOOD_CATEGORIES
    ]

    for loc, org, cat in combos:
        base = (
            _CATEGORY_BASE_DEMAND[cat]
            * _ORG_MULTIPLIER[org]
            * _LOCATION_MULTIPLIER[loc]
        )
        prev_demand = base
        prev_surplus = 0.0

        for dt in dates:
            dow = dt.day_of_week  # 0=Mon .. 6=Sun
            is_weekend = 1 if dow >= 5 else 0
            weekend_factor = 1.22 if is_weekend else 0.96
            season = _season_for_month(dt.month)
            season_factor = 1.15 if season == "festive_post_monsoon" else (1.05 if season == "monsoon" else 1.0)

            # Smooth autoregressive demand + noise
            expected = 0.65 * (base * weekend_factor * season_factor) + 0.35 * prev_demand
            actual_demand = float(max(5.0, expected + rng.normal(0.0, base * 0.08)))

            # Previous requests correlate with recent demand
            previous_requests_kg = float(max(0.0, prev_demand * rng.uniform(0.75, 1.05)))

            # Inventory planned slightly above expected demand (causing occasional surplus)
            planned_buffer = rng.uniform(0.95, 1.28)
            available_inventory_kg = float(max(5.0, expected * planned_buffer + rng.normal(0.0, 2.5)))

            # Sales capped by available inventory
            actual_sales_kg = float(min(available_inventory_kg, actual_demand))
            surplus_kg = float(max(0.0, available_inventory_kg - actual_sales_kg))

            rows.append(
                {
                    "date": dt.strftime("%Y-%m-%d"),
                    "location": loc,
                    "org_type": org,
                    "food_category": cat,
                    "season": season,
                    "available_inventory_kg": round(available_inventory_kg, 2),
                    "historical_avg_sales_kg": round(prev_demand, 2),
                    "previous_requests_kg": round(previous_requests_kg, 2),
                    "previous_surplus_kg": round(prev_surplus, 2),
                    "actual_sales_kg": round(actual_sales_kg, 2),
                    "actual_demand_kg": round(actual_demand, 2),
                    "surplus_kg": round(surplus_kg, 2),
                    "is_synthetic": True,
                }
            )
            prev_demand = actual_demand
            prev_surplus = surplus_kg

    df = pd.DataFrame(rows).sort_values(["date", "location", "org_type", "food_category"]).reset_index(drop=True)
    output_path.parent.mkdir(parents=True, exist_ok=True)
    df.to_csv(output_path, index=False)
    return df


if __name__ == "__main__":
    generated = generate_synthetic_dataset()
    print(f"Generated {len(generated)} synthetic rows at {DEFAULT_DATA_PATH}")
