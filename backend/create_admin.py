"""
Interactive owner-authorized Admin provisioning entrypoint for FoodResQ Nexus.

Run from backend/:
    .\\venv\\Scripts\\python.exe .\\create_admin.py
"""

import sys
from pathlib import Path

# Ensure backend/ is on sys.path when invoked directly.
BACKEND_DIR = Path(__file__).resolve().parent
if str(BACKEND_DIR) not in sys.path:
    sys.path.insert(0, str(BACKEND_DIR))

from scripts.provision_admin import main  # noqa: E402

if __name__ == "__main__":
    sys.exit(main())
