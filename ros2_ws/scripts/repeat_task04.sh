#!/usr/bin/env bash
# 任务四稳定性复测：每种配置跑 N 次（benchmark 带 --settle-seconds），
# 生成 submission/task04-stability.md，并用每组 P95 的中位那次重写 task04-metrics.csv。
set -o pipefail
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
cd "$ROOT" || exit 1
source /opt/ros/jazzy/setup.bash
source "$ROOT/ros2_ws/install/setup.bash"
export ROS_DOMAIN_ID="${ROS_DOMAIN_ID:-43}"

REPEATS=${REPEATS:-3}
SETTLE=${SETTLE:-2}

echo "== 3 配置 x ${REPEATS} 次（settle=${SETTLE}s）=="
rm -rf runs/t4rep_*
for spec in "a_fifo fifo clip_a" "a_latest latest clip_a" "b_latest latest clip_b"; do
  set -- $spec
  name=$1; policy=$2; video=$3
  for run in $(seq 1 "$REPEATS"); do
    echo "--- $name run $run ---"
    python3 ros2_ws/scripts/benchmark.py "assets/${video}.mp4" "runs/t4rep_${name}_r${run}" \
      --policy "$policy" --valid-age-ms 100 --settle-seconds "$SETTLE" 2>&1 | tail -1
  done
done

python3 - "$REPEATS" "$SETTLE" <<'PY'
import csv
import statistics
import sys
from pathlib import Path

repeats, settle = int(sys.argv[1]), int(float(sys.argv[2]))
root = Path.cwd()
runs = root / "runs"
configs = [("A", "fifo", "a_fifo"), ("A", "latest", "a_latest"), ("B", "latest", "b_latest")]

rows, chosen, summary = [], {}, []
for clip, policy, name in configs:
    per = []
    for run in range(1, repeats + 1):
        data = next(csv.DictReader((runs / f"t4rep_{name}_r{run}" / "summary.csv").open()))
        per.append(data)
        rows.append([clip, policy, run, data["published"], data["processed"], data["received"],
                     data["valid_results"], data["over_valid_age"], data["age_p95_ms"],
                     data["raw_recorded"], data["raw_missing"]])
    p95 = [float(d["age_p95_ms"]) for d in per]
    over = [int(d["over_valid_age"]) for d in per]
    missing = [int(d["raw_missing"]) for d in per]
    median_index = sorted(range(len(p95)), key=lambda i: p95[i])[len(p95) // 2]
    chosen[name] = per[median_index]
    line = (f"{clip}/{policy}: P95 min={min(p95):g} median={statistics.median(p95):g} max={max(p95):g}；"
            f"超期 {min(over)}..{max(over)}；缺录 {min(missing)}..{max(missing)}；"
            f"表里取第 {median_index + 1} 次（P95={p95[median_index]:g}）")
    summary.append(line)
    print(line)

lines = ["# Task 4 stability", "",
         f"每种配置重复 {repeats} 次，每次都在 `benchmark.py --settle-seconds {settle}` 下运行：",
         "录包报告已订阅 `/camera/image_raw` 与 `/ball/detection` 后，再等待稳定时间才恢复供图，",
         "避免“刚发现话题、DDS 端点尚未匹配”就把第一帧喂进去的竞态。", "",
         "| 片段 | 策略 | 次数 | 发布 | 处理 | 收到 | 有效 | 超期 | P95(ms) | 入包 | 缺录 |",
         "| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |"]
for row in rows:
    lines.append("| " + " | ".join(str(x) for x in row) + " |")
lines += ["", "## 波动范围", ""] + [f"- {line}" for line in summary]
lines += ["", "`task04-metrics.csv` 取每组 P95 的中位那次；三组缺录都应为 0。", ""]
(root / "submission/task04-stability.md").write_text("\n".join(lines))

header = ["片段", "策略", "订阅深度", "结果有效期_ms", "源端发布帧数", "处理帧数", "跳过帧数",
          "预览收到结果数", "有效结果数", "结果年龄P95_ms", "原图入包帧数", "原图缺录帧数",
          "是否满足预览要求", "是否满足复盘要求"]
out = []
for clip, policy, name in configs:
    d = chosen[name]
    p95, valid_age = float(d["age_p95_ms"]), float(d["valid_age_ms"])
    over = int(d["over_valid_age"])
    _ratio = int(d["valid_results"]) / int(d["received"]) if int(d["received"]) else 0.0
    preview_ok = "是" if (p95 <= 100 and _ratio >= 0.95) else (
        f"否（P95 {p95:g} ms，有效 {d['valid_results']}/{d['received']}={_ratio:.2%}）")
    record_ok = "是" if int(d["raw_missing"]) == 0 else f"否（缺录 {d['raw_missing']} 帧）"
    out.append([clip, policy, 1, f"{valid_age:g}", d["published"], d["processed"], d["skipped"],
                d["received"], d["valid_results"], f"{p95:g}", d["raw_recorded"], d["raw_missing"],
                preview_ok, record_ok])
with (root / "submission/task04-metrics.csv").open("w", newline="") as fh:
    writer = csv.writer(fh)
    writer.writerow(header)
    writer.writerows(out)
print("wrote submission/task04-metrics.csv, submission/task04-stability.md")
PY

echo "PASS: task 4 stability run complete"
