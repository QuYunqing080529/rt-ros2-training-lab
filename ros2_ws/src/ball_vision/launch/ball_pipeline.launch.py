from ament_index_python.packages import get_package_share_directory
from launch import LaunchDescription
from launch.actions import DeclareLaunchArgument, OpaqueFunction, SetLaunchConfiguration
from launch.conditions import IfCondition
from launch.substitutions import LaunchConfiguration
from launch_ros.actions import Node
from launch_ros.parameter_descriptions import ParameterValue
from pathlib import Path

from ball_vision.config_validation import ConfigError, validate_config_file


def arg(name, value_type):
    return ParameterValue(LaunchConfiguration(name), value_type=value_type)


def validate_profile(context):
    profile = LaunchConfiguration("profile").perform(context)
    config = LaunchConfiguration("config").perform(context)
    if profile not in ("debug", "competition"):
        raise RuntimeError(f"profile must be debug or competition, got {profile!r}")
    if not config:
        config = str(Path(get_package_share_directory("ball_vision")) / "config" / f"{profile}.yaml")
    try:
        result = validate_config_file(config, profile)
    except ConfigError as error:
        raise RuntimeError(f"Configuration validation failed: {error}") from error
    effective = ", ".join(
        f"{key}={value} ({result['sources'][key]})"
        for key, value in result["parameters"].items()
    )
    print(f"[ball_pipeline] profile={profile} config={config}")
    print(f"[ball_pipeline] effective thresholds: {effective}")
    return [SetLaunchConfiguration("config", config)]


def generate_launch_description():
    args = {
        "video": "", "config": "", "profile": "debug",
        "paused": "false", "loop": "true", "fps": "30.0", "trace_dir": "",
        "subscription_depth": "10", "pending_policy": "inline", "simulated_delay_ms": "0",
        "valid_age_ms": "100.0", "snapshot_input": "false", "review": "false",
        "snapshot_dir": "runs/snapshots",
        "use_video_source": "true", "use_live_age": "true",
    }
    trace_dir = arg("trace_dir", str)
    return LaunchDescription([
        *[DeclareLaunchArgument(key, default_value=value) for key, value in args.items()],
        OpaqueFunction(function=validate_profile),
        Node(package="ball_vision", executable="video_source", output="screen",
             condition=IfCondition(LaunchConfiguration("use_video_source")),
             parameters=[{"video": arg("video", str), "fps": arg("fps", float),
                          "paused": arg("paused", bool), "loop": arg("loop", bool),
                          "trace_dir": trace_dir}]),
        Node(package="ball_vision", executable="detector", output="screen",
             parameters=[LaunchConfiguration("config"), {
                 "subscription_depth": arg("subscription_depth", int),
                 "pending_policy": arg("pending_policy", str),
                 "simulated_delay_ms": arg("simulated_delay_ms", int),
                 "trace_dir": trace_dir,
             }]),
        Node(package="ball_vision", executable="preview", output="screen",
             parameters=[{"valid_age_ms": arg("valid_age_ms", float), "trace_dir": trace_dir,
                          "snapshot_input": arg("snapshot_input", bool),
                          "snapshot_dir": arg("snapshot_dir", str),
                          "use_live_age": arg("use_live_age", bool)}]),
        Node(package="ball_vision", executable="review", output="screen",
             condition=IfCondition(LaunchConfiguration("review"))),
    ])
