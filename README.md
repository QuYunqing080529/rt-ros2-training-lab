# ROS 2 基础练习

配合 RT 视觉组 《ROS 2 基础》 使用。四题共用一个工作空间，各自从下列起点复跑。实验产物放在 `runs/`，提交的配置、代码和验收摘要按题号整理。

## 从干净工作空间开始

使用 WSL Ubuntu 24.04、ROS 2 Jazzy 和系统 Python。先退出上一课的 Python 虚拟环境。在个人 Fork 中建立工作分支，以下命令均从仓库根目录开始。

```bash
source /opt/ros/jazzy/setup.bash
rosdep install --from-paths ros2_ws/src --ignore-src -r -y
cd ros2_ws
colcon build --symlink-install
cd ..
source ros2_ws/install/setup.bash

ros2 launch ball_vision ball_pipeline.launch.py video:="$PWD/assets/clip_a.mp4"
```

缺少工具时可用 APT 安装 `python3-rosdep` 和 `python3-colcon-common-extensions`。首次使用 rosdep 时先运行 `sudo rosdep init`，再运行 `rosdep update --rosdistro jazzy`。图形巡检可用 `ros-jazzy-rqt-graph` 和 `ros-jazzy-rqt-image-view`。每个新终端先加载本工作空间的 `install/setup.bash`。如果与别的实验互相发现，给本实验所有终端使用相同、独立的 `ROS_DOMAIN_ID`，结束一题后停止本题节点再开下一题。

## 两种供图模式

视频模式（默认，旧命令行为不变）：

```bash
cd ~/rt_vision/rt-ros2-training-lab
source /opt/ros/jazzy/setup.bash
source ros2_ws/install/setup.bash
ros2 launch ball_vision ball_pipeline.launch.py video:="$PWD/assets/clip_a.mp4"
```

`use_video_source` 默认为 `true`，所以旧的视频模式命令完全不用改。

录包模式：终端 1 启动链路，终端 2 回放录包：

```bash
# 终端 1
cd ~/rt_vision/rt-ros2-training-lab
source /opt/ros/jazzy/setup.bash
source ros2_ws/install/setup.bash
ros2 launch ball_vision ball_pipeline.launch.py \
  use_video_source:=false use_live_age:=false
```

```bash
# 终端 2
cd ~/rt_vision/rt-ros2-training-lab
source /opt/ros/jazzy/setup.bash
source ros2_ws/install/setup.bash
ros2 bag record -s mcap -o runs/replay_results --topics /ball/detection
```

```bash
# 终端 3
cd ~/rt_vision/rt-ros2-training-lab
source /opt/ros/jazzy/setup.bash
source ros2_ws/install/setup.bash
ros2 bag play assets/reference_bag --topics /camera/image_raw --rate 0.5 --delay 3
```

> 目录约定：本节手动两终端流程把检测结果录到 `runs/replay_results`；`verify_task1.sh` 使用独立的 `runs/verify_replay_results`，两者不要混用。

- `--rate 0.5`：输入是 30 FPS，慢机器按默认倍率回放时检测端和录制端容易丢帧；半速回放给订阅、检测和落盘留出时间。
- `--delay 3`：给检测节点留出发现回放发布者的时间，避免第一条原图在 DDS 匹配完成前被丢掉。

- `use_video_source:=false`：不启动 `/video_source`，让录包成为 `/camera/image_raw` 的唯一发布者。
- `--topics /camera/image_raw`：必须只回放原图。否则 `/rosbag2_player` 会把录包里的参考 `/ball/detection` 也发布出来，使该话题同时有 `detector` 和 `/rosbag2_player` 两个发布者，预览端还会收到旧参考结果而不是检测节点新生成的结果。
- `use_live_age:=false`：录包使用固定历史时间戳，`preview` 用系统时钟减 stamp 计算年龄，不关闭会持续判 `STALE`、有效计数不增长；该参数必须在启动时传入，因为 `preview` 在构造时只读取一次。

## 原图发布者与检测链路

```mermaid
flowchart LR
  VS["/video_source<br/>视频模式"] -->|/camera/image_raw| DET["/detector"]
  BP["/rosbag2_player<br/>录包模式<br/>--topics /camera/image_raw"] -->|/camera/image_raw| DET
  DET -->|/ball/detection| PREV["/preview"]
```

两种模式互斥：视频模式由 `/video_source` 发布原图，录包模式由 `/rosbag2_player` 发布原图，同一时刻只有一个发布者。核验：

```bash
ros2 topic info /camera/image_raw -v
```

视频模式应看到 `Publisher count: 1`、`Node name: video_source`；录包模式应看到 `Publisher count: 1`、`Node name: rosbag2_player`。

## 任务一　替换视觉链路的输入源

上面的启动入口已经提供视频模式。预置录包为 `assets/reference_bag`，其中包含片段 A 的原图和参考检测结果。用 `ros2 bag info assets/reference_bag` 查看话题。回放只提供原图，重新生成的检测结果另录成一个 MCAP 包，可用下列脚本核对。

任务一取证固定使用 `config=$PWD/ros2_ws/install/share/ball_vision/config/competition.yaml`（`minimum_fill=0.58`），与 `assets/reference_bag` 的参考结果同参数；调试配置与比赛同基线 0.58，调参只在调试配置下做，不用于任务一取证。

> 本节手动流程沿用 `runs/replay_results`；自动证据脚本使用 `runs/verify_replay_results`，两者独立，不要混用。

```bash
python3 ros2_ws/scripts/compare_replay.py assets/reference_bag runs/replay_results
```

按帧号导出原图并核对检测消息：

```bash
python3 ros2_ws/scripts/export_frames.py assets/reference_bag \
  --frames 80,94,104 --out submission/task01-frames \
  --detections runs/replay_results --draw
```

脚本只按 `assets/reference_frames.csv` 的 `frame,stamp_ns` 匹配，不会用 `frame/30` 推算时间戳；导出图与 `frames.csv` 写在 `--out` 目录。`frames.csv` 额外记录 `frame_id` 列；原图与检测消息的坐标系不一致时脚本会报错退出。`--draw` 会把检测框以绿色、线宽 2 画到 `frame_XXX_marked.png`。PNG 只证明画面，检测结果必须以 `--detections` 打出的 `frame=... detections=... boxes=[...]` 为准；该 stamp 没有消息时会明确打印 `message missing`。

任务一证据采用两段提交：先提交代码（launch、`export_frames.py`、`verify_task1.sh`、README），再运行 `bash ros2_ws/scripts/verify_task1.sh` 生成 `submission/task01-evidence.md` 与 `submission/task01-frames/`，最后单独提交证据文件与图片。

接口约定为 `/camera/image_raw` 的 `sensor_msgs/msg/Image` 和 `/ball/detection` 的 `vision_msgs/msg/Detection2DArray`，供图和检测结果使用同一份源图时间戳与坐标系名。回放的历史时间戳仍用于配对，回放模式可通过预览节点的 `use_live_age` 参数关闭实时年龄判定。

片段 A 从 0 数帧，验收帧为 80、94、104。三帧分别对应球可见、完全出画、重新入画。视频顺序播放时可降低 `fps` 观察，录包可降低回放倍率。第 94 帧仍应有对应检测消息，且 `detections` 为空。实际证据以检测消息为准。

## 任务二　参数配置错误的检测与诊断

比赛基线阈值为 `minimum_fill: 0.58`；调试配置 `config/debug.yaml` 使用同一基线 `0.58`；调参时在调试模式下把阈值改大做对照。从以下入口加载指定文件：

```bash
ros2 launch ball_vision ball_pipeline.launch.py video:="$PWD/assets/clip_a.mp4" config:="$PWD/cases/params/explicit_default.yaml"
```

`cases/params/` 提供显式合法值、节点名错配、类型错误三份验收输入。比赛与调试配置的区分、校验与入口由你实现。运行时验证用片段 A 第 80 帧，把调试阈值从 `0.58` 改成浮点数 `1.0`，核对改动前后该帧的检测行为。

## 调试与比赛配置

- 调试配置：`profile` 默认 `debug`，不传 `config` 时加载 `config/debug.yaml`，`minimum_fill=0.58`，与比赛基线一致；旧命令行为不变。
- 比赛配置：传 `profile:=competition`，不传 `config` 时加载 `config/competition.yaml`，`minimum_fill=0.58`。
- 显式配置：`config:=...` 仍可覆盖 profile 对应的默认文件，例如 `config:=$PWD/cases/params/explicit_default.yaml`。
- 判据：`profile=competition` 时必须显式写入 `minimum_fill`，且必须是 float；其余四个阈值键允许缺省并回退默认值。`profile=debug` 时所有阈值键都允许缺省。

```bash
# 调试：默认 0.58
ros2 launch ball_vision ball_pipeline.launch.py video:="$PWD/assets/clip_a.mp4"

# 比赛：默认 0.58
ros2 launch ball_vision ball_pipeline.launch.py \
  profile:=competition video:="$PWD/assets/clip_a.mp4"

# 比赛 + 显式 minimum_fill（其余键来自默认值）
ros2 launch ball_vision ball_pipeline.launch.py \
  profile:=competition video:="$PWD/assets/clip_a.mp4" \
  config:="$PWD/cases/params/explicit_default.yaml"
```

启动时 launch 会打印每个阈值的实际生效值以及来源（`来自配置` 或 `来自默认值`）。也可在启动前单独校验：

```bash
python3 ros2_ws/scripts/validate_config.py \
  cases/params/explicit_default.yaml --profile competition
```

校验失败会在创建任何节点之前阻止 launch；启动后可用 `ros2 node list` 确认没有半启动节点。

## 任务三　保存训练快照与复查录像

启动时暂停供图，可先验证没有图像的情况。预览节点已接好标注图像缓存，预期服务为 `/preview/save_snapshot`，类型为 `std_srvs/srv/Trigger`。

```bash
ros2 launch ball_vision ball_pipeline.launch.py video:="$PWD/assets/clip_a.mp4" paused:=true snapshot_input:=true review:=true
```

需要生成画面时将 `/video_source` 的 `paused` 改为 `false`。快照默认放在 `runs/snapshots/`，可用 `snapshot_dir:=...` 覆盖。

```bash
ros2 service call /preview/save_snapshot std_srvs/srv/Trigger "{}"
```

失败应答示例（无缓存或未开启快照订阅）：

```text
success=False
message='snapshot_input is disabled; restart preview with snapshot_input:=true'
```

```text
success=False
message='no debug image received yet; unpause /video_source and retry'
```

成功应答示例：

```text
success=True
message='/绝对路径/runs/snapshots/snapshot_1700000002666666666_000000.png stamp_ns=1700000002666666666 frame_id=camera_optical_frame'
```

选择服务还是动作：保存快照是一次请求-应答、需要同步返回保存路径或明确失败原因，所以用服务；复查是一条可能持续较久、需要进度反馈和可取消的长任务，所以用动作。

动作的两个起始用例：

```bash
ros2 run ball_vision review_client "$PWD/assets/reference_bag" --start-frame 75 --frame-count 30
ros2 run ball_vision review_client "$PWD/assets/reference_bag" --start-frame 15 --frame-count 90 --cancel-after 0.5
```

动作帧号从 0 开始。两次终态分别应为 `SUCCEEDED` 和 `CANCELED`，取消时的统计只覆盖已经处理的帧。

## 任务四　验证预览实时性与复盘完整性

运行基线前停止其他视觉链路。基线为图像订阅深度 1、Best Effort，节点内部按顺序保留最多 10 个待处理帧；latest 只保留 1 个待处理帧。输入为 30 FPS，实际处理不足 50 ms 时补足到 50 ms。三组运行使用同一份检测阈值和同样的 `simulated_delay_ms=50`、`subscription_depth=1`、`valid_age_ms=100`，只改变策略与输入片段：

```bash
python3 ros2_ws/scripts/benchmark.py assets/clip_a.mp4 runs/task04_a_fifo   --policy fifo   --valid-age-ms 100
python3 ros2_ws/scripts/benchmark.py assets/clip_a.mp4 runs/task04_a_latest --policy latest --valid-age-ms 100
python3 ros2_ws/scripts/benchmark.py assets/clip_b.mp4 runs/task04_b_latest --policy latest --valid-age-ms 100
```

`summary.csv` 汇总源端发布、处理、跳过、有效结果、年龄 P95、原图入包和缺录数量。`missing_raw.csv` 列出具体缺录源帧；`launch.log` 留有实际队列设置与预览状态。帧龄 P95 仅按预览收到的结果计算。暂停恢复用循环播放的链路单独观察，暂停两个实时时钟秒，并核对 `STALE`、`STREAM_LOST` 和新结果恢复。

结论：预览实时性的取舍发生在检测节点的内部待处理队列——fifo 保留历史但年龄超期，latest 丢旧保新但牺牲完整性；原图复盘完整性取决于录包是否直接订阅源话题及其 QoS，与检测节点内部队列无关。

## 任务四证据索引

| 验收条件 | 证据位置 | 复跑命令 |
| --- | --- | --- |
| A 片段 fifo/latest 对照，fifo 基线年龄 P95 超期、latest 无超期 | `submission/task04-evidence.md` 第 2-4 节 | `bash ros2_ws/scripts/verify_task4.sh` |
| `task04-metrics.csv` 三行 14 列，预览/复盘判定由脚本生成 | `submission/task04-evidence.md` 第 5 节 | `bash ros2_ws/scripts/verify_task4.sh` |
| 暂停 2 秒后的 `STALE → STREAM_LOST → DETECTED/NO_DETECTION` | `submission/task04-evidence.md` 第 6 节 | `bash ros2_ws/scripts/verify_task4.sh` |

## 素材与提交

[素材说明与来源](assets/README.md)列出两段输入、验收帧和录包构成。不要提交 `build/`、`install/`、`log/` 或运行时生成的录包。可用 [测量记录表](submission/task04-metrics.csv)填写 A 的两组和 B 的复验。修改个人 README，列出你提交的四题入口和复跑参数。

节点框架源于 RT 视觉组 [篮球检测 ROS 2 示范](https://github.com/Ecrypted-Data/rt-basketball-output-lab/tree/bf48abf5de2e0d5f32d2bb0fd86c30b7080580d9/ros2_ws)。本仓库使用另两段录像和相应的起始配置。

## 任务一证据索引

| 验收条件 | 证据位置 | 复跑命令 |
| --- | --- | --- |
| 视频模式 `/camera/image_raw` 唯一发布者为 `/video_source` | `submission/task01-evidence.md` 第 2 节 | `bash ros2_ws/scripts/verify_task1.sh` |
| 录包模式唯一发布者为 `/rosbag2_player`，且节点列表无 `/video_source` | `submission/task01-evidence.md` 第 3 节 | `bash ros2_ws/scripts/verify_task1.sh` |
| 116 帧时间戳全配对，空/非空不匹配为 0，框差为 0 px | `submission/task01-evidence.md` 第 4 节 | `bash ros2_ws/scripts/verify_task1.sh` |
| 第 94 帧检测消息存在且 `detections=0` | `submission/task01-evidence.md` 第 5 节 | `python3 ros2_ws/scripts/export_frames.py assets/reference_bag --frames 80,94,104 --out submission/task01-frames --detections runs/verify_replay_results --draw` |
| 三帧 PNG、框选 PNG 与 `frames.csv`（含 `frame_id`） | `submission/task01-frames/` | 同上一行的导出命令 |

## 任务三证据索引

| 验收条件 | 证据位置 | 复跑命令 |
| --- | --- | --- |
| 无缓存图时服务返回明确失败 | `submission/task03-evidence.md` 第 2 节 | `bash ros2_ws/scripts/verify_task3.sh` |
| 检出帧快照包含绿色检测圈，且 stamp 与触发检测一致 | `submission/task03-evidence.md` 第 3 节 | `bash ros2_ws/scripts/verify_task3.sh` |
| 完整复查 `SUCCEEDED`、取消复查 `CANCELED` 且统计为部分 | `submission/task03-evidence.md` 第 4、5 节 | `bash ros2_ws/scripts/verify_task3.sh` |

## 任务二证据索引

| 验收条件 | 证据位置 | 复跑命令 |
| --- | --- | --- |
| 两类错误在比赛配置下被拒绝且未启动节点 | `submission/task02-evidence.md` 第 3-4 节 | `bash ros2_ws/scripts/verify_task2.sh` |
| 显式 0.58 可启动、生效值含来源标注 | `submission/task02-evidence.md` 第 2 节 | `bash ros2_ws/scripts/verify_task2.sh` |
| 运行中改参后第 80 帧行为变化（80/196/312） | `submission/task02-evidence.md` 第 5 节 | `bash ros2_ws/scripts/verify_task2.sh` |

## 任务四达标判据

- 判据：结果年龄 **P95 ≤ 100 ms**，且**至少 95% 的结果在有效期内**。
- 理由：单条结果偶发略超 100 ms 属调度抖动，用比例判据比“每次零超期”更稳，也不会掩盖真实退化。
- `verify_task4.sh` 与 `repeat_task04.sh` 都按这一判据断言。

## 任务四稳定性复测

单次实验会受启动竞态影响，因此另有一键复测（每种配置默认 3 次）：

```bash
bash ros2_ws/scripts/repeat_task04.sh          # REPEATS=3、SETTLE=2
```

它调用 `benchmark.py --settle-seconds 2`：录包报告已订阅两个话题后再等 2 秒才恢复供图，
避免“刚发现话题、DDS 端点未匹配”就喂第一帧。结果写入 `submission/task04-stability.md`，
并用每组 P95 的中位那次重写 `submission/task04-metrics.csv`。
