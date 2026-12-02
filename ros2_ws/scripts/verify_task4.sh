#!/usr/bin/env bash
# Reproduce Task 4 benchmark comparison, metrics table, and pause/resume states.
set -Eeo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
cd "$ROOT"

source /opt/ros/jazzy/setup.bash
source "$ROOT/ros2_ws/install/setup.bash"
export ROS_DOMAIN_ID="${ROS_DOMAIN_ID:-42}"

RUNS="$ROOT/runs"
SUBMISSION="$ROOT/submission"
EVIDENCE="$SUBMISSION/task04-evidence.md"
PAUSE_LOG="$RUNS/task04_pause.log"

WRAPPER='import os,signal,sys
try:
    os.setsid()
except OSError:
    pass
signal.signal(signal.SIGINT, signal.SIG_DFL)
os.execvp(sys.argv[1], sys.argv[1:])'

PAUSE_PID=""
STEP="setup"

fail() { echo "FAIL: $*" >&2; exit 1; }
is_running() {
  local stat
  stat=$(ps -o stat= -p "$1" 2>/dev/null | tr -d ' ')
  [[ -n "$stat" && "$stat" != Z* ]]
}
start_bg() {
  local log=$1
  shift
  python3 -c "$WRAPPER" "$@" >"$log" 2>&1 &
  BG_PID=$!
}
stop_bg() {
  local pid=$1 timeout=$2 name=$3 pgid i
  [[ -n "$pid" ]] || return 0
  if ! is_running "$pid"; then
    wait "$pid" 2>/dev/null || true
    return 0
  fi
  pgid=$(ps -o pgid= -p "$pid" 2>/dev/null | tr -d ' ')
  if [[ "$pgid" == "$pid" ]]; then
    kill -INT -- "-$pid" 2>/dev/null || true
  else
    kill -INT "$pid" 2>/dev/null || true
  fi
  for ((i = 0; i < timeout * 10; i++)); do
    if ! is_running "$pid"; then
      wait "$pid" 2>/dev/null || true
      return 0
    fi
    sleep 0.1
  done
  echo "WARN: $name did not exit within ${timeout}s" >&2
  if [[ "$pgid" == "$pid" ]]; then
    kill -KILL -- "-$pid" 2>/dev/null || true
  else
    kill -KILL "$pid" 2>/dev/null || true
  fi
  wait "$pid" 2>/dev/null || true
  return 1
}
wait_for_log() {
  local file=$1 pattern=$2 timeout=$3 i
  for ((i = 0; i < timeout * 10; i++)); do
    if [[ -f "$file" ]] && grep -q -e "$pattern" "$file" 2>/dev/null; then
      return 0
    fi
    sleep 0.1
  done
  echo "Timeout waiting for '$pattern' in $file" >&2
  tail -40 "$file" >&2 || true
  return 1
}
wait_nodes_empty() {
  local timeout=$1 nodes="" i
  for ((i = 0; i < timeout * 10; i++)); do
    nodes=$(ros2 node list 2>/dev/null || true)
    [[ -z "$nodes" ]] && return 0
    sleep 0.2
  done
  echo "Nodes still present:" >&2
  printf '%s\n' "$nodes" >&2
  return 1
}
append_cmd_output() {
  local command=$1 output=$2
  {
    echo '```bash'
    printf '%s\n' "$command"
    echo '```'
    echo
    echo '```text'
    printf '%s\n' "$output"
    echo '```'
    echo
  } >>"$EVIDENCE"
}
append_rc() {
  local label=$1 rc=$2
  printf '`%s` rc=%s\n\n' "$label" "$rc" >>"$EVIDENCE"
}
cleanup() {
  local rc=$?
  set +e
  [[ -n "$PAUSE_PID" ]] && stop_bg "$PAUSE_PID" 20 pause
  exit "$rc"
}
trap cleanup EXIT
trap 'rc=$?; echo "FAIL: step ${STEP} exited with ${rc}" >&2; exit "$rc"' ERR

mkdir -p "$RUNS" "$SUBMISSION"
rm -rf "$RUNS/task04_a_fifo" "$RUNS/task04_a_latest" "$RUNS/task04_b_latest"
rm -f "$PAUSE_LOG" "$RUNS/task04_a_fifo.out" "$RUNS/task04_a_latest.out" "$RUNS/task04_b_latest.out"
: >"$EVIDENCE"

STEP="preflight"
nodes=$(ros2 node list 2>&1 || true)
if [[ -n "$nodes" ]]; then
  printf 'Existing nodes:\n%s\n' "$nodes" >&2
  fail "ros2 node list is not empty on ROS_DOMAIN_ID=$ROS_DOMAIN_ID"
fi

{
  echo "# Task 4 evidence"
  echo
  echo "由 \`ros2_ws/scripts/verify_task4.sh\` 自动生成。"
  echo
  echo "## 1. 环境与阈值"
  echo
} >>"$EVIDENCE"
append_cmd_output "git rev-parse HEAD" "$(git rev-parse HEAD)"
append_cmd_output "printenv ROS_DOMAIN_ID" "$(printenv ROS_DOMAIN_ID)"
append_cmd_output "cat ros2_ws/install/share/ball_vision/config/debug.yaml" \
  "$(cat "$ROOT/ros2_ws/install/share/ball_vision/config/debug.yaml")"

run_benchmark() {
  local label=$1 video=$2 directory=$3 policy=$4
  local out="$RUNS/task04_${label}.out"
  local summary="$ROOT/$directory/summary.csv"
  local command="python3 ros2_ws/scripts/benchmark.py $video $directory --policy $policy --valid-age-ms 100"
  local rc=0
  set +e
  python3 ros2_ws/scripts/benchmark.py "$video" "$directory" --policy "$policy" --valid-age-ms 100 >"$out" 2>&1
  rc=$?
  set -e
  append_cmd_output "$command" "$(cat "$out")"
  append_rc "$label" "$rc"
  [[ "$rc" == "0" ]] || fail "$label benchmark exited with $rc"
  [[ -f "$summary" ]] || fail "$label summary.csv missing"
  append_cmd_output "cat $directory/summary.csv" "$(cat "$summary")"
}

STEP="benchmark A fifo"
{
  echo "## 2. A 片段 fifo"
  echo
} >>"$EVIDENCE"
run_benchmark "task04_a_fifo" "assets/clip_a.mp4" "runs/task04_a_fifo" "fifo"

STEP="benchmark A latest"
{
  echo "## 3. A 片段 latest"
  echo
} >>"$EVIDENCE"
run_benchmark "task04_a_latest" "assets/clip_a.mp4" "runs/task04_a_latest" "latest"

STEP="benchmark B latest"
{
  echo "## 4. B 片段 latest"
  echo
} >>"$EVIDENCE"
run_benchmark "task04_b_latest" "assets/clip_b.mp4" "runs/task04_b_latest" "latest"

STEP="metrics"
{
  echo "## 5. 指标表"
  echo
} >>"$EVIDENCE"
metrics_cmd="python3 ros2_ws/scripts/summarize_task04.py runs/task04_a_fifo/summary.csv runs/task04_a_latest/summary.csv runs/task04_b_latest/summary.csv --out submission/task04-metrics.csv"
metrics_rc=0
metrics_out=$(python3 ros2_ws/scripts/summarize_task04.py \
  "$ROOT/runs/task04_a_fifo/summary.csv" \
  "$ROOT/runs/task04_a_latest/summary.csv" \
  "$ROOT/runs/task04_b_latest/summary.csv" \
  --out "$ROOT/submission/task04-metrics.csv" 2>&1) || metrics_rc=$?
append_cmd_output "$metrics_cmd" "$metrics_out"
append_rc "summarize_task04.py" "$metrics_rc"
[[ "$metrics_rc" == "0" ]] || fail "metrics aggregation failed"
append_cmd_output "cat submission/task04-metrics.csv" "$(cat "$SUBMISSION/task04-metrics.csv")"

STEP="task 4 assertions"
assert_out=$(python3 - <<'PY'
import csv
import sys

paths = {
    "A_fifo": "runs/task04_a_fifo/summary.csv",
    "A_latest": "runs/task04_a_latest/summary.csv",
    "B_latest": "runs/task04_b_latest/summary.csv",
}
rows = {}
for name, path in paths.items():
    with open(path, newline="") as source:
        summaries = list(csv.DictReader(source))
    if len(summaries) != 1:
        raise SystemExit(f"{path}: expected one row")
    rows[name] = summaries[0]

expected_published = {"A_fifo": 116, "A_latest": 116, "B_latest": 101}
for name, row in rows.items():
    print(f"{name}: published={row['published']} raw_missing={row['raw_missing']} "
          f"age_p95_ms={row['age_p95_ms']} over_valid_age={row['over_valid_age']} "
          f"valid_results={row['valid_results']} received={row['received']}")
    assert int(row["published"]) == expected_published[name], name
    assert int(row["raw_missing"]) == 0, name
assert float(rows["A_fifo"]["age_p95_ms"]) > 100, "fifo baseline should exceed 100 ms"
assert int(rows["A_latest"]["over_valid_age"]) == 0, "latest A should have no over-age results"
assert int(rows["B_latest"]["over_valid_age"]) == 0, "latest B should have no over-age results"

with open("submission/task04-metrics.csv", newline="") as source:
    metrics = list(csv.DictReader(source))
expected_columns = 14
if len(metrics) != 3:
    raise SystemExit(f"metrics rows={len(metrics)}, expected 3")
for row in metrics:
    if len(row) != expected_columns or any(value == "" for value in row.values()):
        raise SystemExit(f"metrics row incomplete: {row}")
    print("metrics:", row)
print("TASK4_ASSERTIONS_OK")
PY
) || assert_rc=$?
assert_rc=${assert_rc:-0}
append_cmd_output "python3 (task 4 assertions)" "$assert_out"
append_rc "task 4 assertions" "$assert_rc"
[[ "$assert_rc" == "0" ]] || fail "task 4 summary/metrics assertions failed"

STEP="pause/resume"
{
  echo "## 6. 暂停 2 秒与状态机"
  echo
} >>"$EVIDENCE"
start_bg "$PAUSE_LOG" ros2 launch ball_vision ball_pipeline.launch.py \
  video:="$ROOT/assets/clip_a.mp4" loop:=true
PAUSE_PID=$BG_PID
wait_for_log "$PAUSE_LOG" "STATS" 30 || fail "pause test launch did not start"
pause_marker=$(wc -l <"$PAUSE_LOG")

pause_out=$(ros2 param set /video_source paused true 2>&1)
append_cmd_output "ros2 param set /video_source paused true" "$pause_out"
sleep 2
pause_tail=$(sed -n "$((pause_marker + 1)),\$p" "$PAUSE_LOG")
if ! grep -q "STATE STREAM_LOST" <<<"$pause_tail"; then
  append_cmd_output "STATE lines during pause" "$(grep -o 'STATE [A-Z_]*' <<<"$pause_tail" || true)"
  fail "STREAM_LOST did not appear during the 2 second pause"
fi
resume_out=$(ros2 param set /video_source paused false 2>&1)
append_cmd_output "ros2 param set /video_source paused false" "$resume_out"
for ((i = 0; i < 100; i++)); do
  tail_text=$(sed -n "$((pause_marker + 1)),\$p" "$PAUSE_LOG")
  if grep -q "STATE STREAM_LOST" <<<"$tail_text" && grep -Eq "STATE (DETECTED|NO_DETECTION)" <<<"$tail_text"; then
    break
  fi
  sleep 0.1
done
sleep 0.5

states=$(sed -n "$((pause_marker + 1)),\$p" "$PAUSE_LOG" | grep -o 'STATE [A-Z_]*' || true)
append_cmd_output "STATE lines after pause" "$states"
step_out=$(STATES="$states" python3 - <<'PY'
import os
import re
import sys

states = re.findall(r"STATE ([A-Z_]+)", os.environ["STATES"])
print("states=" + " -> ".join(states))
try:
    stale = states.index("STALE")
    lost = states.index("STREAM_LOST", stale + 1)
except ValueError:
    sys.exit("missing STALE/STREAM_LOST in order")
recovery = next(
    (state for state in states[lost + 1:] if state in ("DETECTED", "NO_DETECTION")),
    None,
)
if recovery is None:
    sys.exit("no DETECTED/NO_DETECTION after STREAM_LOST")
print("PAUSE_SEQUENCE_OK stale->stream_lost->" + recovery)
PY
) || step_rc=$?
step_rc=${step_rc:-0}
append_cmd_output "python3 (pause state assertions)" "$step_out"
append_rc "pause state assertions" "$step_rc"
[[ "$step_rc" == "0" ]] || fail "pause state sequence assertions failed"

stop_bg "$PAUSE_PID" 20 pause || fail "pause test launch did not stop"
PAUSE_PID=""
wait_nodes_empty 15 || fail "nodes remain after pause test"

STEP="final check"
wait_nodes_empty 15 || fail "nodes remain after verification"
{
  echo
  echo "PASS: task 4 verification complete"
  echo
} >>"$EVIDENCE"
echo "PASS: task 4 verification complete"
echo "  evidence: submission/task04-evidence.md"
