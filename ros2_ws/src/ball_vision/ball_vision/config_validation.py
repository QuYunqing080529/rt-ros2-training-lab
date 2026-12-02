"""Validate ball_vision parameter files before any ROS node starts."""
from copy import deepcopy
from pathlib import Path

import yaml

NODE_NAMES = ("detector", "/detector")
THRESHOLD_KEYS = (
    "hsv_low",
    "hsv_high",
    "minimum_fill",
    "minimum_radius",
    "maximum_radius_fraction",
)
FLOAT_KEYS = ("minimum_fill", "minimum_radius", "maximum_radius_fraction")
HSV_LIMITS = (179, 255, 255)
DEFAULTS = {
    "hsv_low": [0, 65, 45],
    "hsv_high": [16, 255, 255],
    "minimum_fill": 0.58,
    "minimum_radius": 7.0,
    "maximum_radius_fraction": 0.13,
}


class ConfigError(ValueError):
    """A parameter file is structurally invalid or has a wrong value type."""


def _type_name(value):
    if isinstance(value, bool):
        return "boolean"
    if isinstance(value, int):
        return "integer"
    if isinstance(value, float):
        return "float"
    if isinstance(value, list):
        return "list"
    if isinstance(value, dict):
        return "mapping"
    if value is None:
        return "null"
    return type(value).__name__


def _read_parameters(path):
    try:
        text = path.read_text()
    except OSError as error:
        raise ConfigError(f"{path}: cannot read parameter file: {error}") from error
    try:
        data = yaml.safe_load(text)
    except yaml.YAMLError as error:
        raise ConfigError(f"{path}: invalid YAML: {error}") from error
    if not isinstance(data, dict) or not data:
        raise ConfigError(f"{path}: expected a mapping with a detector node")
    return data


def _validate_float(path, key, value):
    if not isinstance(value, float):
        raise ConfigError(
            f"{path}: {key}: 声明为 double，实际给的是 {_type_name(value)} "
            f"(value={value!r}); expected float"
        )


def _validate_hsv(path, key, value):
    if not isinstance(value, list) or len(value) != 3:
        raise ConfigError(
            f"{path}: {key}: expected list of 3 integers, got "
            f"{_type_name(value)} (value={value!r})"
        )
    for index, item in enumerate(value):
        if isinstance(item, bool) or not isinstance(item, int):
            raise ConfigError(
                f"{path}: {key}[{index}]: expected integer, got "
                f"{_type_name(item)} (value={item!r})"
            )


def validate_config_file(config_path, profile="debug"):
    """Return the effective threshold mapping or raise ConfigError."""
    if profile not in ("debug", "competition"):
        raise ConfigError(f"unknown profile {profile!r}; expected debug or competition")

    path = Path(config_path)
    data = _read_parameters(path)
    present_names = [name for name in data if name in NODE_NAMES]
    other_names = [name for name in data if name not in NODE_NAMES]
    if other_names:
        raise ConfigError(
            f"{path}: top-level node name(s) {other_names} do not match "
            f"detector or /detector; these overrides will not take effect"
        )
    if len(present_names) != 1:
        raise ConfigError(
            f"{path}: expected exactly one top-level node named detector or /detector"
        )

    node = data[present_names[0]]
    if not isinstance(node, dict) or "ros__parameters" not in node:
        raise ConfigError(
            f"{path}: {present_names[0]} must contain a ros__parameters mapping"
        )
    parameters = node["ros__parameters"]
    if not isinstance(parameters, dict):
        raise ConfigError(f"{path}: ros__parameters must be a mapping")

    unknown = sorted(set(parameters) - set(THRESHOLD_KEYS))
    if unknown:
        raise ConfigError(
            f"{path}: unknown parameter(s) {unknown}; allowed: {list(THRESHOLD_KEYS)}"
        )

    effective = deepcopy(DEFAULTS)
    for key in THRESHOLD_KEYS:
        if key in parameters:
            effective[key] = deepcopy(parameters[key])

    for key in FLOAT_KEYS:
        _validate_float(path, key, effective[key])
    _validate_hsv(path, "hsv_low", effective["hsv_low"])
    _validate_hsv(path, "hsv_high", effective["hsv_high"])

    for index, (low, high, limit) in enumerate(
        zip(effective["hsv_low"], effective["hsv_high"], HSV_LIMITS)
    ):
        if not 0 <= low <= high <= limit:
            raise ConfigError(
                f"{path}: hsv bounds channel {index}: expected "
                f"0 <= hsv_low <= hsv_high <= {limit}, got "
                f"hsv_low={low}, hsv_high={high}"
            )

    if not 0 <= effective["minimum_fill"] <= 1:
        raise ConfigError(
            f"{path}: minimum_fill: expected 0 <= value <= 1, "
            f"got {effective['minimum_fill']!r}"
        )
    if effective["minimum_radius"] <= 0:
        raise ConfigError(
            f"{path}: minimum_radius: expected value > 0, "
            f"got {effective['minimum_radius']!r}"
        )
    if not 0 < effective["maximum_radius_fraction"] <= 1:
        raise ConfigError(
            f"{path}: maximum_radius_fraction: expected 0 < value <= 1, "
            f"got {effective['maximum_radius_fraction']!r}"
        )

    if profile == "competition" and "minimum_fill" not in parameters:
        raise ConfigError(
            f"{path}: profile=competition requires an explicit minimum_fill"
        )

    return {
        "path": str(path),
        "profile": profile,
        "provided": sorted(parameters),
        "parameters": effective,
        "sources": {
            key: ("来自配置" if key in parameters else "来自默认值")
            for key in THRESHOLD_KEYS
        },
    }
