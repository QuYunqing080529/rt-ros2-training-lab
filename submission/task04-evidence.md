# Task 4 evidence

由 `ros2_ws/scripts/verify_task4.sh` 自动生成。

## 1. 环境与阈值

```bash
git rev-parse HEAD
```

```text
78d8ba389c252d46414e859ef59f805abb776301
```

```bash
git describe --always --tags
```

```text
78d8ba3
```

```bash
printenv ROS_DOMAIN_ID
```

```text
55
```

```bash
cat ros2_ws/install/share/ball_vision/config/debug.yaml
```

```text
# 调试配置：minimum_fill=0.58，与比赛基线一致；调参时在这里把阈值改大做对照。
detector:
  ros__parameters:
    hsv_low: [0, 65, 45]
    hsv_high: [16, 255, 255]
    minimum_fill: 0.58
    minimum_radius: 7.0
    maximum_radius_fraction: 0.13
```

## 2. A 片段 fifo

首轮即通过：原图缺录 0 帧。

```bash
python3 ros2_ws/scripts/benchmark.py assets/clip_a.mp4 runs/task04_a_fifo --policy fifo --valid-age-ms 100
```

```text
settling 2s after subscriptions
{'video': 'clip_a.mp4', 'policy': 'fifo', 'published': 116, 'processed': 86, 'skipped': 30, 'received': 86, 'valid_age_ms': 100.0, 'valid_results': 3, 'over_valid_age': 83, 'age_p95_ms': 473.75, 'app_wait_p95_ms': 421.78, 'raw_recorded': 116, 'raw_missing': 0}
```

`task04_a_fifo` rc=0

```bash
cat runs/task04_a_fifo/summary.csv
```

```text
video,policy,published,processed,skipped,received,valid_age_ms,valid_results,over_valid_age,age_p95_ms,app_wait_p95_ms,raw_recorded,raw_missing
clip_a.mp4,fifo,116,86,30,86,100.0,3,83,473.75,421.78,116,0
```

```bash
保留的各轮产物
```

```text
/home/QYQ/rt_vision/rt-ros2-training-lab/runs/task04_a_fifo_attempt-1
/home/QYQ/rt_vision/rt-ros2-training-lab/runs/task04_a_fifo_attempt-1.out
```

## 3. A 片段 latest

首轮即通过：原图缺录 0 帧。

```bash
python3 ros2_ws/scripts/benchmark.py assets/clip_a.mp4 runs/task04_a_latest --policy latest --valid-age-ms 100
```

```text
settling 2s after subscriptions
{'video': 'clip_a.mp4', 'policy': 'latest', 'published': 116, 'processed': 77, 'skipped': 39, 'received': 77, 'valid_age_ms': 100.0, 'valid_results': 77, 'over_valid_age': 0, 'age_p95_ms': 84.44, 'app_wait_p95_ms': 30.92, 'raw_recorded': 116, 'raw_missing': 0}
```

`task04_a_latest` rc=0

```bash
cat runs/task04_a_latest/summary.csv
```

```text
video,policy,published,processed,skipped,received,valid_age_ms,valid_results,over_valid_age,age_p95_ms,app_wait_p95_ms,raw_recorded,raw_missing
clip_a.mp4,latest,116,77,39,77,100.0,77,0,84.44,30.92,116,0
```

```bash
保留的各轮产物
```

```text
/home/QYQ/rt_vision/rt-ros2-training-lab/runs/task04_a_latest_attempt-1
/home/QYQ/rt_vision/rt-ros2-training-lab/runs/task04_a_latest_attempt-1.out
```

## 4. B 片段 latest

首轮即通过：原图缺录 0 帧。

```bash
python3 ros2_ws/scripts/benchmark.py assets/clip_b.mp4 runs/task04_b_latest --policy latest --valid-age-ms 100
```

```text
settling 2s after subscriptions
{'video': 'clip_b.mp4', 'policy': 'latest', 'published': 101, 'processed': 67, 'skipped': 34, 'received': 67, 'valid_age_ms': 100.0, 'valid_results': 67, 'over_valid_age': 0, 'age_p95_ms': 85.19, 'app_wait_p95_ms': 32.62, 'raw_recorded': 101, 'raw_missing': 0}
```

`task04_b_latest` rc=0

```bash
cat runs/task04_b_latest/summary.csv
```

```text
video,policy,published,processed,skipped,received,valid_age_ms,valid_results,over_valid_age,age_p95_ms,app_wait_p95_ms,raw_recorded,raw_missing
clip_b.mp4,latest,101,67,34,67,100.0,67,0,85.19,32.62,101,0
```

```bash
保留的各轮产物
```

```text
/home/QYQ/rt_vision/rt-ros2-training-lab/runs/task04_b_latest_attempt-1
/home/QYQ/rt_vision/rt-ros2-training-lab/runs/task04_b_latest_attempt-1.out
```

## 5. 指标表

```bash
cat submission/task04-metrics.csv
```

```text
片段,策略,订阅深度,结果有效期_ms,源端发布帧数,处理帧数,跳过帧数,预览收到结果数,有效结果数,结果年龄P95_ms,原图入包帧数,原图缺录帧数,是否满足预览要求,是否满足复盘要求
A,fifo,1,100,116,86,30,86,2,482.61,116,0,"否（over_valid_age=84, valid_results=2/86）",是
A,latest,1,100,116,77,39,77,77,84.38,116,0,是,是
B,latest,1,100,101,67,34,67,67,84.51,101,0,是,是
```

指标表由 `ros2_ws/scripts/repeat_task04.sh` 取第二轮每组 P95 的中位那次生成；
本节只读取并展示它，不用单次运行覆盖。单次运行的原始输出见第 2–4 节。

```bash
python3 (task 4 assertions)
```

```text
A_fifo: published=116 raw_missing=0 age_p95_ms=473.75 over_valid_age=83 valid_results=3 received=86
A_latest: published=116 raw_missing=0 age_p95_ms=84.44 over_valid_age=0 valid_results=77 received=77
B_latest: published=101 raw_missing=0 age_p95_ms=85.19 over_valid_age=0 valid_results=67 received=67
A_latest: valid_ratio=1.000 (>= 0.95) age_p95_ms=84.44
B_latest: valid_ratio=1.000 (>= 0.95) age_p95_ms=85.19
metrics: {'片段': 'A', '策略': 'fifo', '订阅深度': '1', '结果有效期_ms': '100', '源端发布帧数': '116', '处理帧数': '86', '跳过帧数': '30', '预览收到结果数': '86', '有效结果数': '2', '结果年龄P95_ms': '482.61', '原图入包帧数': '116', '原图缺录帧数': '0', '是否满足预览要求': '否（over_valid_age=84, valid_results=2/86）', '是否满足复盘要求': '是'}
metrics: {'片段': 'A', '策略': 'latest', '订阅深度': '1', '结果有效期_ms': '100', '源端发布帧数': '116', '处理帧数': '77', '跳过帧数': '39', '预览收到结果数': '77', '有效结果数': '77', '结果年龄P95_ms': '84.38', '原图入包帧数': '116', '原图缺录帧数': '0', '是否满足预览要求': '是', '是否满足复盘要求': '是'}
metrics: {'片段': 'B', '策略': 'latest', '订阅深度': '1', '结果有效期_ms': '100', '源端发布帧数': '101', '处理帧数': '67', '跳过帧数': '34', '预览收到结果数': '67', '有效结果数': '67', '结果年龄P95_ms': '84.51', '原图入包帧数': '101', '原图缺录帧数': '0', '是否满足预览要求': '是', '是否满足复盘要求': '是'}
TASK4_ASSERTIONS_OK
```

`task 4 assertions` rc=0

## 6. 暂停 2 秒与状态机

```bash
ros2 param set /video_source paused true
```

```text
Set parameter successful
```

```bash
ros2 param set /video_source paused false
```

```text
Set parameter successful
```

```bash
STATE lines after pause
```

```text
STATE STALE
STATE STREAM_LOST
STATE NO_DETECTION
STATE DETECTED
STATE NO_DETECTION
```

```bash
python3 (pause state assertions)
```

```text
states=STALE -> STREAM_LOST -> NO_DETECTION -> DETECTED -> NO_DETECTION
PAUSE_SEQUENCE_OK stale->stream_lost->NO_DETECTION
```

`pause state assertions` rc=0

## 7. 重复测量与达标判据

达标判据（本任务采用）：P95 ≤ 100 ms，且至少 **95%** 的结果在有效期内。单条结果偶发略超 100 ms
属调度抖动，因此用比例判据，而不是要求每次运行零超期。

`benchmark.py --settle-seconds 2`：录包报告已订阅两个话题后再等 2 秒才供图，避免启动竞态。
`ros2_ws/scripts/repeat_task04.sh` 每种配置跑 3 次，归档两轮共 18 次
（逐次数据 `submission/task04-stability.md`，第一轮原始日志 `submission/task04-round1.log`）：
三组原图缺录每次都是 0（18/18）。18 次 = 6 次 fifo + 12 次 latest；latest 12 次里 11 次零超期，
1 次为 76/77 条有效（98.70%，P95 85.27 ms），仍满足 95% 判据；fifo 基线每次超期 83–84、P95 459.18–483.59 ms。

指标表取最近一轮每组 P95 的中位那次（fifo 482.61 ms、A/latest 84.38 ms、B/latest 84.51 ms）。


PASS: task 4 verification complete

