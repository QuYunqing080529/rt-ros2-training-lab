# Task 2 evidence

由 `ros2_ws/scripts/verify_task2.sh` 自动生成。

## 1. 环境

```bash
git rev-parse HEAD
```

```text
f61cf832f414695f15a4b1caf061f2fe27e07720
```

```bash
git describe --always --tags
```

```text
f61cf83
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
54
```

```bash
colcon build --merge-install --symlink-install
```

## 2. competition + explicit_default 启动

```bash
ros2 launch ball_vision ball_pipeline.launch.py profile:=competition config:=/home/QYQ/rt_vision/rt-ros2-training-lab/cases/params/explicit_default.yaml video:=/home/QYQ/rt_vision/rt-ros2-training-lab/assets/clip_a.mp4 paused:=true
```

```text
[INFO] [launch]: All log files can be found below /home/QYQ/.ros/log/2026-12-03-16-04-23-685164-DESKTOP-UPNISAJ-194033
[INFO] [launch]: Default logging verbosity is set to INFO
[ball_pipeline] profile=competition config=/home/QYQ/rt_vision/rt-ros2-training-lab/cases/params/explicit_default.yaml
[ball_pipeline] effective thresholds: hsv_low=[0, 65, 45] (来自默认值), hsv_high=[16, 255, 255] (来自默认值), minimum_fill=0.58 (来自配置), minimum_radius=7.0 (来自默认值), maximum_radius_fraction=0.13 (来自默认值)
[INFO] [video_source-1]: process started with pid [194043]
[INFO] [detector-2]: process started with pid [194044]
[INFO] [preview-3]: process started with pid [194045]
[detector-2] [INFO] [1796285064.462111743] [detector]: Effective minimum_fill=0.58
[video_source-1] [INFO] [1796285064.469034654] [video_source]: Source started at 30 fps
[detector-2] [INFO] [1796285064.566049290] [detector]: subscription_depth=10 pending_policy=inline
[detector-2] [INFO] [1796285064.566451686] [detector]: pending_queue_capacity=0
[preview-3] [INFO] [1796285065.545925848] [preview]: STATS received=0 valid=0 detected=0
[preview-3] [INFO] [1796285066.528253179] [preview]: STATS received=0 valid=0 detected=0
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

## 2b. debug + 省略 minimum_fill 启动

```bash
ros2 launch ball_vision ball_pipeline.launch.py profile:=debug config:=/home/QYQ/rt_vision/rt-ros2-training-lab/ros2_ws/src/ball_vision/config/debug_defaults.yaml video:=/home/QYQ/rt_vision/rt-ros2-training-lab/assets/clip_a.mp4 paused:=true
```

```text
[ball_pipeline] effective thresholds: hsv_low=[0, 65, 45] (来自配置), hsv_high=[16, 255, 255] (来自配置), minimum_fill=0.58 (来自默认值), minimum_radius=7.0 (来自配置), maximum_radius_fraction=0.13 (来自配置)
```

## 3. competition + wrong_node 失败

```bash
ros2 launch ball_vision ball_pipeline.launch.py profile:=competition config:=/home/QYQ/rt_vision/rt-ros2-training-lab/cases/params/wrong_node.yaml paused:=true
```

```text
[INFO] [launch]: All log files can be found below /home/QYQ/.ros/log/2026-12-03-16-04-32-328718-DESKTOP-UPNISAJ-194327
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
[INFO] [launch]: All log files can be found below /home/QYQ/.ros/log/2026-12-03-16-04-33-320897-DESKTOP-UPNISAJ-194335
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
| 80 | 1796285080689748759 | 1 |
| 312 | 1796285088422771945 | 0 |
| 428 | 1796285092289086535 | 0 |
```

frame 80 是第一圈素材第 80 帧；312/428 是第三、四圈的全局播放帧号（每圈 116 帧）。改参在第一圈结束后进行，并用 ros2 param get 确认 1.0 生效后才继续取样，因此 80 为改参前、312/428 为改参后；第二圈的第 80 帧（196）可能正好落在改参生效瞬间，不作为判据。


PASS: task 2 verification complete

