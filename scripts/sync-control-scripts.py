"""Refresh or verify the offline review copies of the desktop game's controllers."""

import argparse
import sys
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "godot"
DESTINATION = ROOT / "00_控制脚本_可直接复制"


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="Verify copies without writing")
    args = parser.parse_args()
    if not args.check:
        DESTINATION.mkdir(exist_ok=True)
    originals = sorted(SOURCE.glob("*.gd"))
    if not originals:
        raise RuntimeError(f"No runtime scripts in {SOURCE}")
    issues = []
    for original in originals:
        target = DESTINATION / original.name
        data = original.read_bytes()
        if target.is_file() and target.read_bytes() == data:
            continue
        if args.check:
            issues.append(f"Missing or different: {target.name}")
        else:
            target.write_bytes(data)
    expected = {item.name for item in originals}
    for extra in sorted(DESTINATION.glob("*.gd")):
        if extra.name not in expected:
            issues.append(f"No matching runtime source: {extra.name}")
    if issues:
        print("\n".join(issues), file=sys.stderr)
        return 1
    print(f"{len(originals)} control scripts match the active Godot project.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
