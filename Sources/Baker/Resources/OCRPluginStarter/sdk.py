"""Check the local adapter protocol or package the two starter files."""

import argparse
import json
from pathlib import Path
import subprocess
import sys
import tempfile
from uuid import uuid4
from zipfile import ZIP_DEFLATED, ZipFile


ROOT = Path(__file__).resolve().parent
FILES = ("plugin.json", "plugin.py")


def invoke(project: Path, operation: str, **fields: object) -> dict:
    request = {"schema": 1, "id": str(uuid4()), "operation": operation, **fields}
    result = subprocess.run(
        [sys.executable, "-I", "-B", str(project / "plugin.py")],
        input=json.dumps(request),
        text=True,
        capture_output=True,
        timeout=30,
        check=True,
    )
    response = json.loads(result.stdout)
    if response.get("schema") != 1 or response.get("id") != request["id"]:
        raise ValueError(f"{operation}: invalid response schema or ID")
    return response


def check(project: Path) -> None:
    manifest = json.loads((project / "plugin.json").read_text(encoding="utf-8"))
    if not invoke(project, "probe").get("ok"):
        raise ValueError("The adapter probe failed")
    if "formula" in manifest["operations"]:
        # Small valid PNG, so real implementations can also decode the fixture.
        image_bytes = bytes.fromhex(
            "89504e470d0a1a0a0000000d4948445200000001000000010804000000b51c0c02"
            "0000000b4944415478da6364f80f00010501012718e3660000000049454e44ae426082"
        )
        with tempfile.TemporaryDirectory() as directory:
            image = Path(directory) / "fixture.png"
            image.write_bytes(image_bytes)
            response = invoke(project, "formula", input={"path": str(image)})
        latex = response.get("latex")
        if not response.get("ok") or not isinstance(latex, str) or not latex.strip():
            raise ValueError("Formula must return non-empty LaTeX")
        if len(latex) > 8000 or len(latex.encode("utf-8")) > 32768:
            raise ValueError("LaTeX exceeds Baker’s formula limits")
    print("Adapter checks passed.")


def pack(project: Path, output: Path) -> None:
    if output.suffix.lower() != ".zip":
        raise ValueError("Choose a .zip output path")
    with tempfile.TemporaryDirectory(dir=output.parent) as directory:
        staging = Path(directory) / "plugin.zip"
        with ZipFile(staging, "w", compression=ZIP_DEFLATED) as archive:
            for name in FILES:
                source = project / name
                if source.is_symlink() or not source.is_file():
                    raise ValueError(f"{name} must be a regular file")
                archive.write(source, arcname=name)
        try:
            output.hardlink_to(staging)
        except FileExistsError as error:
            raise ValueError(f"{output} already exists. Choose a new ZIP path.") from error
    print(output)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--project", type=Path, default=ROOT)
    commands = parser.add_subparsers(dest="command", required=True)
    commands.add_parser("check", help="Run the adapter against a small local fixture")
    pack_parser = commands.add_parser("pack", help="Create a new ZIP")
    pack_parser.add_argument("output", type=Path)
    args = parser.parse_args()
    try:
        if args.command == "check":
            check(args.project)
        else:
            pack(args.project, args.output)
    except (OSError, ValueError, subprocess.SubprocessError) as error:
        parser.exit(1, f"{error}\n")


if __name__ == "__main__":
    main()
