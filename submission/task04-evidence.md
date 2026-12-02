# Task 4 evidence

由 `ros2_ws/scripts/verify_task4.sh` 自动生成。

## 1. 环境与阈值

```bash
git rev-parse HEAD
```

```text
1a3d932e1521ffff93ba6340eb898bc80b7b0d33
```

```bash
printenv ROS_DOMAIN_ID
```

```text
42
```

```bash
cat ros2_ws/install/share/ball_vision/config/debug.yaml
```

```text
# 调试配置：minimum_fill=0.5，比比赛基线更宽松，便于观察检测框。
detector:
  ros__parameters:
    hsv_low: [0, 65, 45]
    hsv_high: [16, 255, 255]
    minimum_fill: 0.5
    minimum_radius: 7.0
    maximum_radius_fraction: 0.13
```

## 2. A 片段 fifo

```bash
python3 ros2_ws/scripts/benchmark.py assets/clip_a.mp4 runs/task04_a_fifo --policy fifo --valid-age-ms 100
```

```text
{'video': 'clip_a.mp4', 'policy': 'fifo', 'published': 116, 'processed': 86, 'skipped': 30, 'received': 86, 'valid_age_ms': 100.0, 'valid_results': 3, 'over_valid_age': 83, 'age_p95_ms': 482.04, 'app_wait_p95_ms': 428.7, 'raw_recorded': 116, 'raw_missing': 0}
```

`task04_a_fifo` rc=0

```bash
cat runs/task04_a_fifo/summary.csv
```

```text
video,policy,published,processed,skipped,received,valid_age_ms,valid_results,over_valid_age,age_p95_ms,app_wait_p95_ms,raw_recorded,raw_missing
clip_a.mp4,fifo,116,86,30,86,100.0,3,83,482.04,428.7,116,0
```

## 3. A 片段 latest

```bash
python3 ros2_ws/scripts/benchmark.py assets/clip_a.mp4 runs/task04_a_latest --policy latest --valid-age-ms 100
```

```text
{'video': 'clip_a.mp4', 'policy': 'latest', 'published': 116, 'processed': 77, 'skipped': 39, 'received': 77, 'valid_age_ms': 100.0, 'valid_results': 77, 'over_valid_age': 0, 'age_p95_ms': 84.48, 'app_wait_p95_ms': 32.34, 'raw_recorded': 116, 'raw_missing': 0}
```

`task04_a_latest` rc=0

```bash
cat runs/task04_a_latest/summary.csv
```

```text
video,policy,published,processed,skipped,received,valid_age_ms,valid_results,over_valid_age,age_p95_ms,app_wait_p95_ms,raw_recorded,raw_missing
clip_a.mp4,latest,116,77,39,77,100.0,77,0,84.48,32.34,116,0
```

## 4. B 片段 latest

```bash
python3 ros2_ws/scripts/benchmark.py assets/clip_b.mp4 runs/task04_b_latest --policy latest --valid-age-ms 100
```

```text
{'video': 'clip_b.mp4', 'policy': 'latest', 'published': 101, 'processed': 67, 'skipped': 34, 'received': 67, 'valid_age_ms': 100.0, 'valid_results': 67, 'over_valid_age': 0, 'age_p95_ms': 83.58, 'app_wait_p95_ms': 31.79, 'raw_recorded': 101, 'raw_missing': 0}
```

`task04_b_latest` rc=0

```bash
cat runs/task04_b_latest/summary.csv
```

```text
video,policy,published,processed,skipped,received,valid_age_ms,valid_results,over_valid_age,age_p95_ms,app_wait_p95_ms,raw_recorded,raw_missing
clip_b.mp4,latest,101,67,34,67,100.0,67,0,83.58,31.79,101,0
```

## 5. 指标表

```bash
python3 ros2_ws/scripts/summarize_task04.py runs/task04_a_fifo/summary.csv runs/task04_a_latest/summary.csv runs/task04_b_latest/summary.csv --out submission/task04-metrics.csv
```

```text
Wrote 3 rows to /home/QYQ/rt_vision/rt-ros2-training-lab/submission/task04-metrics.csv
片段=A, 策略=fifo, 订阅深度=1, 结果有效期_ms=100.0, 源端发布帧数=116, 处理帧数=86, 跳过帧数=30, 预览收到结果数=86, 有效结果数=3, 结果年龄P95_ms=482.04, 原图入包帧数=116, 原图缺录帧数=0, 是否满足预览要求=否（over_valid_age=83, valid_results=3/86）, 是否满足复盘要求=是
片段=A, 策略=latest, 订阅深度=1, 结果有效期_ms=100.0, 源端发布帧数=116, 处理帧数=77, 跳过帧数=39, 预览收到结果数=77, 有效结果数=77, 结果年龄P95_ms=84.48, 原图入包帧数=116, 原图缺录帧数=0, 是否满足预览要求=是, 是否满足复盘要求=是
片段=B, 策略=latest, 订阅深度=1, 结果有效期_ms=100.0, 源端发布帧数=101, 处理帧数=67, 跳过帧数=34, 预览收到结果数=67, 有效结果数=67, 结果年龄P95_ms=83.58, 原图入包帧数=101, 原图缺录帧数=0, 是否满足预览要求=是, 是否满足复盘要求=是
```

`summarize_task04.py` rc=0

```bash
cat submission/task04-metrics.csv
```

```text
片段,策略,订阅深度,结果有效期_ms,源端发布帧数,处理帧数,跳过帧数,预览收到结果数,有效结果数,结果年龄P95_ms,原图入包帧数,原图缺录帧数,是否满足预览要求,是否满足复盘要求
A,fifo,1,100.0,116,86,30,86,3,482.04,116,0,"否（over_valid_age=83, valid_results=3/86）",是
A,latest,1,100.0,116,77,39,77,77,84.48,116,0,是,是
B,latest,1,100.0,101,67,34,67,67,83.58,101,0,是,是
```

```bash
python3 (task 4 assertions)
```

```text
A_fifo: published=116 raw_missing=0 age_p95_ms=482.04 over_valid_age=83 valid_results=3 received=86
A_latest: published=116 raw_missing=0 age_p95_ms=84.48 over_valid_age=0 valid_results=77 received=77
B_latest: published=101 raw_missing=0 age_p95_ms=83.58 over_valid_age=0 valid_results=67 received=67
metrics: {'片段': 'A', '策略': 'fifo', '订阅深度': '1', '结果有效期_ms': '100.0', '源端发布帧数': '116', '处理帧数': '86', '跳过帧数': '30', '预览收到结果数': '86', '有效结果数': '3', '结果年龄P95_ms': '482.04', '原图入包帧数': '116', '原图缺录帧数': '0', '是否满足预览要求': '否（over_valid_age=83, valid_results=3/86）', '是否满足复盘要求': '是'}
metrics: {'片段': 'A', '策略': 'latest', '订阅深度': '1', '结果有效期_ms': '100.0', '源端发布帧数': '116', '处理帧数': '77', '跳过帧数': '39', '预览收到结果数': '77', '有效结果数': '77', '结果年龄P95_ms': '84.48', '原图入包帧数': '116', '原图缺录帧数': '0', '是否满足预览要求': '是', '是否满足复盘要求': '是'}
metrics: {'片段': 'B', '策略': 'latest', '订阅深度': '1', '结果有效期_ms': '100.0', '源端发布帧数': '101', '处理帧数': '67', '跳过帧数': '34', '预览收到结果数': '67', '有效结果数': '67', '结果年龄P95_ms': '83.58', '原图入包帧数': '101', '原图缺录帧数': '0', '是否满足预览要求': '是', '是否满足复盘要求': '是'}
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
STATE DETECTED
STATE NO_DETECTION
STATE STALE
STATE STREAM_LOST
STATE NO_DETECTION
STATE DETECTED
STATE NO_DETECTION
STATE DETECTED
STATE NO_DETECTION
```

```bash
python3 (pause state assertions)
```

```text
states=DETECTED -> NO_DETECTION -> STALE -> STREAM_LOST -> NO_DETECTION -> DETECTED -> NO_DETECTION -> DETECTED -> NO_DETECTION
PAUSE_SEQUENCE_OK stale->stream_lost->NO_DETECTION
```

`pause state assertions` rc=0


PASS: task 4 verification complete

