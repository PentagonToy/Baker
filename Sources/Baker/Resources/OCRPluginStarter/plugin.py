"""A local demo adapter. Replace recognize_formula with your own implementation."""

import json
from pathlib import Path
import sys


def recognize_formula(image_path: Path) -> str:
    if not image_path.is_file():
        raise ValueError("The selected image is unavailable")
    return "x^2 + 1"  # Fixed demonstration output. This function performs no OCR.


def main() -> None:
    request = json.load(sys.stdin)
    response = {"schema": 1, "id": request["id"], "ok": False}
    try:
        if request["schema"] == 1 and request["operation"] == "probe":
            response["ok"] = True
        elif request["schema"] == 1 and request["operation"] == "formula":
            response["latex"] = recognize_formula(Path(request["input"]["path"]))
            response["ok"] = True
    except (OSError, ValueError, KeyError):
        pass
    print(json.dumps(response))


if __name__ == "__main__":
    main()
