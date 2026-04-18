from __future__ import annotations

import pathlib
import sys


CURRENT_DIR = pathlib.Path(__file__).resolve().parent
if str(CURRENT_DIR) not in sys.path:
    sys.path.insert(0, str(CURRENT_DIR))

from repo_retention_runtime import enforce_repo_retention, main


__all__ = ["enforce_repo_retention", "main"]


if __name__ == "__main__":
    raise SystemExit(main())
