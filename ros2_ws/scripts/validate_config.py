#!/usr/bin/env python3
"""Validate a ball_vision parameter file without starting any ROS node."""
import argparse
import sys
from pathlib import Path

try:
    from ball_vision.config_validation import ConfigError, validate_config_file
except ModuleNotFoundError:
    sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "src" / "ball_vision"))
    from ball_vision.config_validation import ConfigError, validate_config_file


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("config", type=Path)
    parser.add_argument("--profile", choices=("debug", "competition"), default="debug")
    args = parser.parse_args()

    try:
        result = validate_config_file(args.config, args.profile)
    except ConfigError as error:
        print(f"ERROR: {error}", file=sys.stderr)
        return 1

    print(f"OK: {result['path']} profile={result['profile']}")
    print("effective: " + ", ".join(
        f"{key}={value} ({result['sources'][key]})"
        for key, value in result["parameters"].items()
    ))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
