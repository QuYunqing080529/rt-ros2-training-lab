# Task 1 evidence

由 `ros2_ws/scripts/verify_task1.sh` 自动生成。

## 1. 环境

```bash
git rev-parse HEAD
```

```text
14c51ef20e810687db36f7014a541716e06f0b3f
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
42
```

```bash
colcon build --merge-install --symlink-install
```

## 2. 视频模式

### 启动命令

```bash
ros2 launch ball_vision ball_pipeline.launch.py video:="$PWD/assets/clip_a.mp4"
```

```bash
ros2 node list
```

```text
/detector
/preview
/video_source
```

```bash
ros2 topic info -v /camera/image_raw
```

```text
Type: sensor_msgs/msg/Image

Publisher count: 1

Node name: video_source
Node namespace: /
Topic type: sensor_msgs/msg/Image
Topic type hash: RIHS01_d31d41a9a4c4bc8eae9be757b0beed306564f7526c88ea6a4588fb9582527d47
Endpoint type: PUBLISHER
GID: 01.0f.f4.d1.bc.3d.a4.52.00.00.00.00.00.00.13.03
QoS profile:
  Reliability: BEST_EFFORT
  History (Depth): UNKNOWN
  Durability: VOLATILE
  Lifespan: Infinite
  Deadline: Infinite
  Liveliness: AUTOMATIC
  Liveliness lease duration: Infinite

Subscription count: 1

Node name: detector
Node namespace: /
Topic type: sensor_msgs/msg/Image
Topic type hash: RIHS01_d31d41a9a4c4bc8eae9be757b0beed306564f7526c88ea6a4588fb9582527d47
Endpoint type: SUBSCRIPTION
GID: 01.0f.f4.d1.bd.3d.dd.7c.00.00.00.00.00.00.15.04
QoS profile:
  Reliability: BEST_EFFORT
  History (Depth): UNKNOWN
  Durability: VOLATILE
  Lifespan: Infinite
  Deadline: Infinite
  Liveliness: AUTOMATIC
  Liveliness lease duration: Infinite
```

```bash
ros2 topic info -v /camera/image_raw | awk '/^Publisher count:/{print; p=1; next} /^Subscription count:/{p=0} p && /^Node name:/{print}'
```

```text
Publisher count: 1
Node name: video_source
```

```bash
ros2 topic info -v /camera/image_raw | grep -c 'Endpoint type: PUBLISHER'
```

```text
1
```

## 3. 录包模式

### 启动命令

```bash
ros2 launch ball_vision ball_pipeline.launch.py use_video_source:=false use_live_age:=false
```

### 回放命令

```bash
ros2 bag record -s mcap -o runs/verify_replay_results --topics /ball/detection
ros2 bag play assets/reference_bag --topics /camera/image_raw --rate 0.5 --delay 3
```

```bash
ros2 node list
```

```text
/detector
/preview
```

```bash
ros2 topic info -v /camera/image_raw
```

```text
Type: sensor_msgs/msg/Image

Publisher count: 0

Subscription count: 1

Node name: detector
Node namespace: /
Topic type: sensor_msgs/msg/Image
Topic type hash: RIHS01_d31d41a9a4c4bc8eae9be757b0beed306564f7526c88ea6a4588fb9582527d47
Endpoint type: SUBSCRIPTION
GID: 01.0f.f4.d1.5c.3e.39.35.00.00.00.00.00.00.15.04
QoS profile:
  Reliability: BEST_EFFORT
  History (Depth): UNKNOWN
  Durability: VOLATILE
  Lifespan: Infinite
  Deadline: Infinite
  Liveliness: AUTOMATIC
  Liveliness lease duration: Infinite
```

```bash
ros2 topic info -v /camera/image_raw | grep -c 'Endpoint type: PUBLISHER'
```

```text
0
```

```bash
ros2 node list
```

```text
/detector
/preview
/rosbag2_player
/rosbag2_recorder
```

```bash
ros2 topic info -v /camera/image_raw
```

```text
Type: sensor_msgs/msg/Image

Publisher count: 1

Node name: rosbag2_player
Node namespace: /
Topic type: sensor_msgs/msg/Image
Topic type hash: RIHS01_d31d41a9a4c4bc8eae9be757b0beed306564f7526c88ea6a4588fb9582527d47
Endpoint type: PUBLISHER
GID: 01.0f.f4.d1.db.3e.77.6c.00.00.00.00.00.00.14.03
QoS profile:
  Reliability: RELIABLE
  History (Depth): UNKNOWN
  Durability: VOLATILE
  Lifespan: Infinite
  Deadline: Infinite
  Liveliness: AUTOMATIC
  Liveliness lease duration: Infinite

Subscription count: 1

Node name: detector
Node namespace: /
Topic type: sensor_msgs/msg/Image
Topic type hash: RIHS01_d31d41a9a4c4bc8eae9be757b0beed306564f7526c88ea6a4588fb9582527d47
Endpoint type: SUBSCRIPTION
GID: 01.0f.f4.d1.5c.3e.39.35.00.00.00.00.00.00.15.04
QoS profile:
  Reliability: BEST_EFFORT
  History (Depth): UNKNOWN
  Durability: VOLATILE
  Lifespan: Infinite
  Deadline: Infinite
  Liveliness: AUTOMATIC
  Liveliness lease duration: Infinite
```

```bash
ros2 topic info -v /camera/image_raw | awk '/^Publisher count:/{print; p=1; next} /^Subscription count:/{p=0} p && /^Node name:/{print}'
```

```text
Publisher count: 1
Node name: rosbag2_player
```

```bash
ros2 topic info -v /camera/image_raw | grep -c 'Endpoint type: PUBLISHER'
```

```text
1
```

## 4. 时间戳配对

```bash
python3 ros2_ws/scripts/compare_replay.py assets/reference_bag runs/verify_replay_results
```

```text
Recorded raw stamps: 116
Raw stamps without detections messages: original=0, replay=0
Result stamps without recorded raw frame: original=0, replay=0
Paired stamps: 116, empty/non-empty mismatches: 0
Maximum paired box coordinate/size difference: 0 px
```

## 5. 三帧证据

```bash
python3 ros2_ws/scripts/export_frames.py assets/reference_bag --frames 80,94,104 --out submission/task01-frames --detections runs/verify_replay_results
```

```text
[OK] frame=80 stamp_ns=1700000002666666666 -> submission/task01-frames/frame_080.png
[OK] frame=94 stamp_ns=1700000003133333333 -> submission/task01-frames/frame_094.png
[OK] frame=104 stamp_ns=1700000003466666666 -> submission/task01-frames/frame_104.png
frame=80 stamp_ns=1700000002666666666 detections=1 boxes=[(108.0, 82.0, 60.0, 60.0)]
frame=94 stamp_ns=1700000003133333333 detections=0 boxes=[]
frame=104 stamp_ns=1700000003466666666 detections=1 boxes=[(47.0, 111.0, 70.0, 70.0)]
[MANIFEST] submission/task01-frames/frames.csv
[STATS] /camera/image_raw messages=116, /ball/detection messages=116
Exported 3/3 frames to submission/task01-frames
```

| frame | stamp_ns | detections | PNG |
| --- | --- | --- | --- |
| 80 | 1700000002666666666 | 1 | submission/task01-frames/frame_080.png |
| 94 | 1700000003133333333 | 0 | submission/task01-frames/frame_094.png |
| 104 | 1700000003466666666 | 1 | submission/task01-frames/frame_104.png |

PNG 只证明画面；第 94 帧的检测结果以第 5 节 `--detections` 的输出为准。

## 6. 复跑命令

```bash
ros2 launch ball_vision ball_pipeline.launch.py video:="$PWD/assets/clip_a.mp4"
```

```bash
ros2 launch ball_vision ball_pipeline.launch.py use_video_source:=false use_live_age:=false
ros2 bag play assets/reference_bag --topics /camera/image_raw --rate 0.5 --delay 3
```

```bash
bash ros2_ws/scripts/verify_task1.sh
```

