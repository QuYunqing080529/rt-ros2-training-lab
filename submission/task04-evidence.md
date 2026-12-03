# Task 4 evidence

由 `ros2_ws/scripts/verify_task4.sh` 自动生成。

## 1. 环境与阈值

```bash
git rev-parse HEAD
```

```text
2453e48de860626ec3f5e6b3c9db97421c578ca3
```

```bash
git describe --always --tags
```

```text
2453e48
```

```bash
printenv ROS_DOMAIN_ID
```

```text
52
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

```bash
python3 ros2_ws/scripts/benchmark.py assets/clip_a.mp4 runs/task04_a_fifo --policy fifo --valid-age-ms 100
```

```text
settling 2s after subscriptions
{'video': 'clip_a.mp4', 'policy': 'fifo', 'published': 116, 'processed': 85, 'skipped': 31, 'received': 85, 'valid_age_ms': 100.0, 'valid_results': 1, 'over_valid_age': 84, 'age_p95_ms': 477.73, 'app_wait_p95_ms': 425.43, 'raw_recorded': 114, 'raw_missing': 2}
```

`task04_a_fifo` rc=0

```bash
cat runs/task04_a_fifo/summary.csv
```

```text
video,policy,published,processed,skipped,received,valid_age_ms,valid_results,over_valid_age,age_p95_ms,app_wait_p95_ms,raw_recorded,raw_missing
clip_a.mp4,fifo,116,85,31,85,100.0,1,84,477.73,425.43,114,2
```

## 3. A 片段 latest

```bash
python3 ros2_ws/scripts/benchmark.py assets/clip_a.mp4 runs/task04_a_latest --policy latest --valid-age-ms 100
```

```text
settling 2s after subscriptions
{'video': 'clip_a.mp4', 'policy': 'latest', 'published': 116, 'processed': 77, 'skipped': 39, 'received': 77, 'valid_age_ms': 100.0, 'valid_results': 77, 'over_valid_age': 0, 'age_p95_ms': 83.82, 'app_wait_p95_ms': 31.52, 'raw_recorded': 116, 'raw_missing': 0}
```

`task04_a_latest` rc=0

```bash
cat runs/task04_a_latest/summary.csv
```

```text
video,policy,published,processed,skipped,received,valid_age_ms,valid_results,over_valid_age,age_p95_ms,app_wait_p95_ms,raw_recorded,raw_missing
clip_a.mp4,latest,116,77,39,77,100.0,77,0,83.82,31.52,116,0
```

## 4. B 片段 latest

```bash
python3 ros2_ws/scripts/benchmark.py assets/clip_b.mp4 runs/task04_b_latest --policy latest --valid-age-ms 100
```

```text
settling 2s after subscriptions
{'video': 'clip_b.mp4', 'policy': 'latest', 'published': 101, 'processed': 67, 'skipped': 34, 'received': 67, 'valid_age_ms': 100.0, 'valid_results': 67, 'over_valid_age': 0, 'age_p95_ms': 83.4, 'app_wait_p95_ms': 31.66, 'raw_recorded': 101, 'raw_missing': 0}
```

`task04_b_latest` rc=0

```bash
cat runs/task04_b_latest/summary.csv
```

```text
video,policy,published,processed,skipped,received,valid_age_ms,valid_results,over_valid_age,age_p95_ms,app_wait_p95_ms,raw_recorded,raw_missing
clip_b.mp4,latest,101,67,34,67,100.0,67,0,83.4,31.66,101,0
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
A_fifo: published=116 raw_missing=2 age_p95_ms=477.73 over_valid_age=84 valid_results=1 received=85
```

`task 4 assertions` rc=1

