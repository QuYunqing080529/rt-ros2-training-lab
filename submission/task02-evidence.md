# Task 2 evidence

由 `ros2_ws/scripts/verify_task2.sh` 自动生成。

## 1. 环境

```bash
git rev-parse HEAD
```

```text
51fae651f22fbc8a522ab18dfbc6092b599dd40f
```

```bash
git describe --always --tags
```

```text
51fae65
```

```bash
printenv ROS_DISTRO
```

```text
jazzy
```

```bash
printenv ROS_DOMAIN_ID
```

```text
49
```

```bash
colcon build --merge-install --symlink-install
```

## 2. competition + explicit_default 启动

```bash
ros2 launch ball_vision ball_pipeline.launch.py profile:=competition config:=/home/QYQ/rt_vision/rt-ros2-training-lab/cases/params/explicit_default.yaml video:=/home/QYQ/rt_vision/rt-ros2-training-lab/assets/clip_a.mp4 paused:=true
```

```text
[INFO] [launch]: All log files can be found below /home/QYQ/.ros/log/2026-12-03-08-08-30-330931-DESKTOP-UPNISAJ-145481
[INFO] [launch]: Default logging verbosity is set to INFO
[ball_pipeline] profile=competition config=/home/QYQ/rt_vision/rt-ros2-training-lab/cases/params/explicit_default.yaml
[ball_pipeline] effective thresholds: hsv_low=[0, 65, 45] (来自默认值), hsv_high=[16, 255, 255] (来自默认值), minimum_fill=0.58 (来自配置), minimum_radius=7.0 (来自默认值), maximum_radius_fraction=0.13 (来自默认值)
[INFO] [video_source-1]: process started with pid [145493]
[INFO] [detector-2]: process started with pid [145494]
[INFO] [preview-3]: process started with pid [145495]
[detector-2] [INFO] [1796256511.370008727] [detector]: Effective minimum_fill=0.58
[video_source-1] [INFO] [1796256511.419192273] [video_source]: Source started at 30 fps
[detector-2] [INFO] [1796256511.687691884] [detector]: subscription_depth=10 pending_policy=inline
[detector-2] [INFO] [1796256511.688329152] [detector]: pending_queue_capacity=0
[preview-3] [INFO] [1796256512.853656730] [preview]: STATS received=0 valid=0 detected=0
[preview-3] [INFO] [1796256513.830637251] [preview]: STATS received=0 valid=0 detected=0
```

```bash
ros2 node list
```

```text
/detector
/preview
/video_source
```

`competition + explicit_default launch` rc=0

## 3. competition + wrong_node 失败

```bash
ros2 launch ball_vision ball_pipeline.launch.py profile:=competition config:=/home/QYQ/rt_vision/rt-ros2-training-lab/cases/params/wrong_node.yaml paused:=true
```

```text
[INFO] [launch]: All log files can be found below /home/QYQ/.ros/log/2026-12-03-08-08-35-433919-DESKTOP-UPNISAJ-145636
[INFO] [launch]: Default logging verbosity is set to INFO
[ERROR] [launch]: Caught exception in launch (see debug for traceback): Configuration validation failed: /home/QYQ/rt_vision/rt-ros2-training-lab/cases/params/wrong_node.yaml: top-level node name(s) ['old_detector'] do not match detector or /detector; these overrides will not take effect
```

`competition + wrong_node launch` rc=1

```bash
ros2 node list
```

```text

```

## 4. competition + wrong_type 失败

```bash
ros2 launch ball_vision ball_pipeline.launch.py profile:=competition config:=/home/QYQ/rt_vision/rt-ros2-training-lab/cases/params/wrong_type.yaml paused:=true
```

```text
[INFO] [launch]: All log files can be found below /home/QYQ/.ros/log/2026-12-03-08-08-36-354863-DESKTOP-UPNISAJ-145644
[INFO] [launch]: Default logging verbosity is set to INFO
[ERROR] [launch]: Caught exception in launch (see debug for traceback): Configuration validation failed: /home/QYQ/rt_vision/rt-ros2-training-lab/cases/params/wrong_type.yaml: minimum_fill: 声明为 double，实际给的是 integer (value=1); expected float
```

`competition + wrong_type launch` rc=1

```bash
ros2 node list
```

```text

```

## 5. 运行中改参

```bash
ros2 launch ball_vision ball_pipeline.launch.py video:=/home/QYQ/rt_vision/rt-ros2-training-lab/assets/clip_a.mp4 loop:=true trace_dir:=/home/QYQ/rt_vision/rt-ros2-training-lab/runs/task02_runtime paused:=true
```

```text
[ball_pipeline] effective thresholds: hsv_low=[0, 65, 45] (来自配置), hsv_high=[16, 255, 255] (来自配置), minimum_fill=0.58 (来自配置), minimum_radius=7.0 (来自配置), maximum_radius_fraction=0.13 (来自配置)
```

```bash
ros2 param set /video_source paused false
```

```text
Set parameter successful
```

```bash
ros2 param get /detector minimum_fill（改参前）
```

```text
Double value is: 0.58
```

```bash
ros2 param set /detector minimum_fill 1.0
```

```text
Set parameter successful
```

```bash
ros2 param get /detector minimum_fill（改参后）
```

```text
Double value is: 1.0
```

```bash
python3 - <<'PY' (parse source.csv/preview.csv)
```

```text
| frame | stamp_ns | detections |
| --- | --- | --- |
| 80 | 1796256524172856155 | 1 |
| 312 | 1796256531906170859 | 0 |
| 428 | 1796256535773165031 | 0 |
```

frame 80 是第一圈素材第 80 帧；312/428 是第三、四圈的全局播放帧号（每圈 116 帧）。改参在第一圈结束后进行，并用 ros2 param get 确认 1.0 生效后才继续取样，因此 80 为改参前、312/428 为改参后；第二圈的第 80 帧（196）可能正好落在改参生效瞬间，不作为判据。


PASS: task 2 verification complete

