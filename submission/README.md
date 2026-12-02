# 提交总入口

## 回归环境

- WSL2 Ubuntu 24.04
- ROS 2 Jazzy
- 分支：`feat/ros2-basics-self`
- 干净 clone 的提交：`1bbf9edd0da357800bd6d692156a7ac6ead7508c`
- 回归使用 `ROS_DOMAIN_ID=142`，与日常开发隔离
- 构建命令：

```bash
cd ros2_ws
colcon build --merge-install --symlink-install
```

构建结果：`2 packages finished [17.0s]`。干净 clone 位于临时目录 `/tmp/rt-ros2-training-lab-clean-final`，不复用工作区。

## 四题回归结果

在干净 clone 根目录依次执行：

```bash
./ros2_ws/scripts/verify_task1.sh
./ros2_ws/scripts/verify_task2.sh
./ros2_ws/scripts/verify_task3.sh
./ros2_ws/scripts/verify_task4.sh
```

| 题目 | 复跑脚本 | 证据文件 | 用时 | 结果 |
| --- | --- | --- | ---: | --- |
| 任务一：供图模式与帧取证 | `ros2_ws/scripts/verify_task1.sh` | `submission/task01-evidence.md` | 31 s | PASS |
| 任务二：配置校验与运行中改参 | `ros2_ws/scripts/verify_task2.sh` | `submission/task02-evidence.md` | 24 s | PASS |
| 任务三：快照服务与复查动作 | `ros2_ws/scripts/verify_task3.sh` | `submission/task03-evidence.md` | 14 s | PASS |
| 任务四：预览实时性与复盘完整性 | `ros2_ws/scripts/verify_task4.sh` | `submission/task04-evidence.md` | 47 s | PASS |

四次运行合计约 116 秒。每个脚本结束都检查过 `ros2 node list` 为空。

## 交付文件

- 任务一证据：`submission/task01-evidence.md`，附带 `submission/task01-frames/`（PNG、marked PNG、`frames.csv`）。
- 任务二证据：`submission/task02-evidence.md`。
- 任务三证据：`submission/task03-evidence.md`。
- 任务四证据：`submission/task04-evidence.md`，指标表 `submission/task04-metrics.csv`，稳定性复测 `submission/task04-stability.md`（3 次/配置，`ros2_ws/scripts/repeat_task04.sh`）。
- 任务三归档快照：`submission/task03-snapshots/task03-snapshot.png`。

任务四指标均由 `ros2_ws/scripts/summarize_task04.py` 从三份 `summary.csv` 生成，不手填。

## 备注

- 任务一取证固定使用比赛配置 `competition.yaml`（`minimum_fill=0.588`），与 `assets/reference_bag` 同参数。
- 任务四 benchmark 不传 `config`，使用安装后的 `config/debug.yaml`（`minimum_fill=0.58`）；该阈值已写入 `submission/task04-evidence.md` 第 1 节。
- 运行时配置、launch 与服务/动作协议均未改动 `detection.py` 的算法和 `preview.py` 的状态机语义。
