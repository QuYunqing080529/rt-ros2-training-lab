# Task 3 evidence

由 `ros2_ws/scripts/verify_task3.sh` 自动生成。

## 1. 环境

```bash
git rev-parse HEAD
```

```text
77e4a06c3e6a785be12fb930e220f9ee81c2efdb
```

```bash
git describe --always --tags
```

```text
77e4a06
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
48
```

```bash
colcon build --merge-install --symlink-install
```

```bash
ros2 launch ball_vision ball_pipeline.launch.py video:=/home/QYQ/rt_vision/rt-ros2-training-lab/assets/clip_a.mp4 paused:=true snapshot_input:=true review:=true snapshot_dir:=/home/QYQ/rt_vision/rt-ros2-training-lab/runs/task03_snapshots
```

```text
[INFO] [launch]: All log files can be found below /home/QYQ/.ros/log/2026-12-03-08-06-13-919877-DESKTOP-UPNISAJ-143345
[INFO] [launch]: Default logging verbosity is set to INFO
[ball_pipeline] profile=debug config=/home/QYQ/rt_vision/rt-ros2-training-lab/ros2_ws/install/share/ball_vision/config/debug.yaml
[ball_pipeline] effective thresholds: hsv_low=[0, 65, 45] (来自配置), hsv_high=[16, 255, 255] (来自配置), minimum_fill=0.58 (来自配置), minimum_radius=7.0 (来自配置), maximum_radius_fraction=0.13 (来自配置)
[INFO] [video_source-1]: process started with pid [143358]
[INFO] [detector-2]: process started with pid [143359]
[INFO] [preview-3]: process started with pid [143360]
[INFO] [review-4]: process started with pid [143361]
[video_source-1] [INFO] [1796256375.490947109] [video_source]: Source started at 30 fps
[detector-2] [INFO] [1796256375.499244799] [detector]: Effective minimum_fill=0.58
[detector-2] [INFO] [1796256375.857992486] [detector]: subscription_depth=10 pending_policy=inline
[detector-2] [INFO] [1796256375.858480353] [detector]: pending_queue_capacity=0
[preview-3] [INFO] [1796256376.936618714] [preview]: STATS received=0 valid=0 detected=0
[preview-3] [INFO] [1796256377.915779639] [preview]: STATS received=0 valid=0 detected=0
```

## 2. 场景 A：无缓存图时服务失败

```bash
python3 (snapshot failure probe)
```

```text
success=False
message=no debug image received yet; unpause /video_source and retry
```

`snapshot failure probe` rc=0

## 3. 场景 B：检出帧保存快照

```bash
ros2 param set /video_source paused false
```

```text
Set parameter successful
```

```bash
python3 (snapshot detected-frame probe)
```

```text
CALL trigger_stamp_ns=1796256382589726233 detections=1 success=True message=/home/QYQ/rt_vision/rt-ros2-training-lab/runs/task03_snapshots/snapshot_1796256382589726233_000000.png stamp_ns=1796256382589726233 frame_id=camera_optical_frame
IMAGE path=/home/QYQ/rt_vision/rt-ros2-training-lab/runs/task03_snapshots/snapshot_1796256382589726233_000000.png width=416 height=300 green_pixels=852 valid_components=1
SNAPSHOT_OK stamp_ns=1796256382589726233 trigger_stamp_ns=1796256382589726233 frame_id=camera_optical_frame
```

`snapshot detected-frame probe` rc=0

```bash
ros2 param set /video_source paused true
```

```text
Set parameter successful
```

## 4. 场景 C：完整复查

```bash
ros2 run ball_vision review_client /home/QYQ/rt_vision/rt-ros2-training-lab/assets/reference_bag --start-frame 75 --frame-count 30
```

```text
Goal accepted
Feedback: 10 frames, 2 detections
Feedback: 20 frames, 2 detections
Feedback: 30 frames, 6 detections
Status: SUCCEEDED
Result: Completed requested segment; frames=30; detections=6
```

`full review` rc=0

## 5. 场景 D：取消复查

```bash
ros2 run ball_vision review_client /home/QYQ/rt_vision/rt-ros2-training-lab/assets/reference_bag --start-frame 15 --frame-count 90 --cancel-after 0.5
```

```text
Goal accepted
Feedback: 10 frames, 0 detections
Feedback: 20 frames, 0 detections
Cancellation acknowledged
Status: CANCELED
Result: Canceled; these counts are partial; frames=24; detections=0
```

`cancel review` rc=0

取消帧数随取消时机变化：本次 24 帧（历史运行观察到 22–24 帧）。

## 6. 场景 E：snapshot_input 未开启时的失败应答

```bash
python3 (snapshot disabled probe)
```

```text
success=False
message=snapshot_input is disabled; restart preview with snapshot_input:=true
```

`snapshot disabled probe` rc=0


PASS: task 3 verification complete

