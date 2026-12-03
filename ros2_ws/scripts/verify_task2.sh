#!/usr/bin/env bash
# Reproduce Task 2 configuration validation and runtime parameter evidence.
set -Eeo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
cd "$ROOT"

source /opt/ros/jazzy/setup.bash
source "$ROOT/ros2_ws/install/setup.bash"
export ROS_DOMAIN_ID="${ROS_DOMAIN_ID:-42}"

RUNS="$ROOT/runs"
SUBMISSION="$ROOT/submission"
EVIDENCE="$SUBMISSION/task02-evidence.md"
TRACE="$RUNS/task02_runtime"
STARTUP_LOG="$RUNS/task02_verify_startup.log"
RUNTIME_LOG="$RUNS/task02_verify_runtime.log"

STARTUP_CMD="ros2 launch ball_vision ball_pipeline.launch.py profile:=competition config:=$ROOT/cases/params/explicit_default.yaml video:=$ROOT/assets/clip_a.mp4 paused:=true"
WRONG_NODE_CMD="ros2 launch ball_vision ball_pipeline.launch.py profile:=competition config:=$ROOT/cases/params/wrong_node.yaml paused:=true"
WRONG_TYPE_CMD="ros2 launch ball_vision ball_pipeline.launch.py profile:=competition config:=$ROOT/cases/params/wrong_type.yaml paused:=true"
RUNTIME_CMD="ros2 launch ball_vision ball_pipeline.launch.py video:=$ROOT/assets/clip_a.mp4 loop:=true trace_dir:=$TRACE paused:=true"

WRAPPER='import os,signal,sys
try:
    os.setsid()
except OSError:
    pass
signal.signal(signal.SIGINT, signal.SIG_DFL)
os.execvp(sys.argv[1], sys.argv[1:])'

STARTUP_PID=""
RUNTIME_PID=""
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
  LAST_WAIT_RC=0
  [[ -n "$pid" ]] || return 0
  if ! is_running "$pid"; then
    wait "$pid" 2>/dev/null || LAST_WAIT_RC=$?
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
      wait "$pid" 2>/dev/null || LAST_WAIT_RC=$?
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
  wait "$pid" 2>/dev/null || LAST_WAIT_RC=$?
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

wait_for_node() {
  local name=$1 timeout=$2 nodes i
  for ((i = 0; i < timeout * 10; i++)); do
    nodes=$(ros2 node list 2>/dev/null || true)
    grep -qx "$name" <<<"$nodes" && return 0
    sleep 0.1
  done
  echo "Timeout waiting for node $name; last list:" >&2
  printf '%s\n' "$nodes" >&2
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
wait_for_source_frame() {
  local frame=$1 timeout=$2 i
  for ((i = 0; i < timeout * 10; i++)); do
    grep -q "^${frame}," "$TRACE/source.csv" 2>/dev/null && return 0
    sleep 0.1
  done
  return 1
}
source_stamp() {
  awk -F, -v frame="$1" '$1==frame {gsub(/\r/,"",$2); print $2; exit}' "$TRACE/source.csv"
}
wait_for_preview_stamp() {
  local stamp=$1 timeout=$2 i
  for ((i = 0; i < timeout * 10; i++)); do
    grep -q "^${stamp}," "$TRACE/preview.csv" 2>/dev/null && return 0
    sleep 0.1
  done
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
  [[ -n "$RUNTIME_PID" ]] && stop_bg "$RUNTIME_PID" 20 runtime
  [[ -n "$STARTUP_PID" ]] && stop_bg "$STARTUP_PID" 20 startup
  exit "$rc"
}
trap cleanup EXIT
trap 'rc=$?; echo "FAIL: step ${STEP} exited with ${rc}" >&2; exit "$rc"' ERR

mkdir -p "$RUNS" "$SUBMISSION"
rm -rf "$TRACE"
rm -f "$STARTUP_LOG" "$RUNTIME_LOG"
: >"$EVIDENCE"

STEP="preflight"
nodes=$(ros2 node list 2>&1 || true)
if [[ -n "$nodes" ]]; then
  printf 'Existing nodes:\n%s\n' "$nodes" >&2
  fail "ros2 node list is not empty on ROS_DOMAIN_ID=$ROS_DOMAIN_ID"
fi

{
  echo "# Task 2 evidence"
  echo
  echo "由 \`ros2_ws/scripts/verify_task2.sh\` 自动生成。"
  echo
  echo "## 1. 环境"
  echo
} >>"$EVIDENCE"
append_cmd_output "git rev-parse HEAD" "$(git rev-parse HEAD)"
append_cmd_output "git describe --always --tags" "$(git describe --always --tags)"
append_cmd_output "printenv ROS_DISTRO" "$(printenv ROS_DISTRO)"
append_cmd_output "printenv ROS_DOMAIN_ID" "$(printenv ROS_DOMAIN_ID)"
{
  echo '```bash'
  echo 'colcon build --merge-install --symlink-install'
  echo '```'
  echo
} >>"$EVIDENCE"

STEP="competition + explicit_default"
{
  echo "## 2. competition + explicit_default 启动"
  echo
} >>"$EVIDENCE"
start_bg "$STARTUP_LOG" ros2 launch ball_vision ball_pipeline.launch.py \
  profile:=competition config:="$ROOT/cases/params/explicit_default.yaml" \
  video:="$ROOT/assets/clip_a.mp4" paused:=true
STARTUP_PID=$BG_PID
wait_for_log "$STARTUP_LOG" "STATS" 30 || fail "explicit_default did not start"
wait_for_node /detector 15 || fail "detector node did not appear"
wait_for_node /video_source 15 || fail "video_source node did not appear"
startup_out=$(cat "$STARTUP_LOG")
startup_nodes=$(ros2 node list 2>&1 || true)
append_cmd_output "$STARTUP_CMD" "$startup_out"
append_cmd_output "ros2 node list" "$startup_nodes"
grep -q 'profile=competition' "$STARTUP_LOG" || fail "competition profile not logged"
grep -q 'minimum_fill=0.58 (来自配置)' "$STARTUP_LOG" || fail "minimum_fill did not come from config"
grep -q 'hsv_low=.*来自默认值' "$STARTUP_LOG" || fail "missing default-origin annotation"
grep -qx '/detector' <<<"$startup_nodes" || fail "detector did not start"
grep -qx '/video_source' <<<"$startup_nodes" || fail "video_source did not start"
stop_bg "$STARTUP_PID" 20 startup || fail "startup launch did not stop"
startup_rc=$LAST_WAIT_RC
append_rc "competition + explicit_default launch" "$startup_rc"
[[ "$startup_rc" == "0" ]] || fail "successful startup exited with $startup_rc, expected 0"
STARTUP_PID=""
wait_nodes_empty 15 || fail "nodes remain after startup"

STEP="debug with omitted minimum_fill"
{
  echo "## 2b. debug + 省略 minimum_fill 启动"
  echo
} >>"$EVIDENCE"
DEFAULTS_LOG="$RUNS/task02_defaults_launch.log"
DEFAULTS_CMD="ros2 launch ball_vision ball_pipeline.launch.py profile:=debug config:=$ROOT/ros2_ws/src/ball_vision/config/debug_defaults.yaml video:=$ROOT/assets/clip_a.mp4 paused:=true"
start_bg "$DEFAULTS_LOG" ros2 launch ball_vision ball_pipeline.launch.py \
  profile:=debug config:="$ROOT/ros2_ws/src/ball_vision/config/debug_defaults.yaml" \
  video:="$ROOT/assets/clip_a.mp4" paused:=true
DEFAULTS_PID=$BG_PID
wait_for_log "$DEFAULTS_LOG" "STATS" 30 || fail "debug + omitted minimum_fill did not start"
defaults_effective=$(grep -m1 'effective thresholds' "$DEFAULTS_LOG")
append_cmd_output "$DEFAULTS_CMD" "$defaults_effective"
grep -q 'minimum_fill=0.58 (来自默认值)' "$DEFAULTS_LOG" || fail "minimum_fill did not fall back to the default value"
stop_bg "$DEFAULTS_PID" 20 defaults || fail "defaults launch did not stop"
DEFAULTS_PID=""
wait_nodes_empty 15 || fail "nodes remain after the omitted-minimum_fill startup"

STEP="competition + wrong_node"
{
  echo "## 3. competition + wrong_node 失败"
  echo
} >>"$EVIDENCE"
wrong_node_rc=0
wrong_node_out=$(ros2 launch ball_vision ball_pipeline.launch.py \
  profile:=competition config:="$ROOT/cases/params/wrong_node.yaml" paused:=true 2>&1) || wrong_node_rc=$?
append_cmd_output "$WRONG_NODE_CMD" "$wrong_node_out"
append_rc "competition + wrong_node launch" "$wrong_node_rc"
[[ "$wrong_node_rc" == "1" ]] || fail "wrong_node launch exited with $wrong_node_rc, expected 1"
wrong_node_nodes=$(ros2 node list 2>&1 || true)
append_cmd_output "ros2 node list" "$wrong_node_nodes"
[[ -z "$wrong_node_nodes" ]] || fail "wrong_node left nodes: $wrong_node_nodes"

STEP="competition + wrong_type"
{
  echo "## 4. competition + wrong_type 失败"
  echo
} >>"$EVIDENCE"
wrong_type_rc=0
wrong_type_out=$(ros2 launch ball_vision ball_pipeline.launch.py \
  profile:=competition config:="$ROOT/cases/params/wrong_type.yaml" paused:=true 2>&1) || wrong_type_rc=$?
append_cmd_output "$WRONG_TYPE_CMD" "$wrong_type_out"
append_rc "competition + wrong_type launch" "$wrong_type_rc"
[[ "$wrong_type_rc" == "1" ]] || fail "wrong_type launch exited with $wrong_type_rc, expected 1"
wrong_type_nodes=$(ros2 node list 2>&1 || true)
append_cmd_output "ros2 node list" "$wrong_type_nodes"
[[ -z "$wrong_type_nodes" ]] || fail "wrong_type left nodes: $wrong_type_nodes"

STEP="runtime parameter change"
{
  echo "## 5. 运行中改参"
  echo
} >>"$EVIDENCE"
start_bg "$RUNTIME_LOG" ros2 launch ball_vision ball_pipeline.launch.py \
  video:="$ROOT/assets/clip_a.mp4" loop:=true trace_dir:="$TRACE" paused:=true
RUNTIME_PID=$BG_PID
wait_for_log "$RUNTIME_LOG" "STATS" 30 || fail "runtime launch did not start"
wait_for_node /detector 15 || fail "detector node did not appear for runtime"
runtime_effective=$(grep -m1 'effective thresholds' "$RUNTIME_LOG" || true)
append_cmd_output "$RUNTIME_CMD" "$runtime_effective"
append_cmd_output "ros2 param set /video_source paused false" "$(ros2 param set /video_source paused false 2>&1)"
wait_for_source_frame 115 30 || fail "did not reach end of first loop"
stamp115=$(source_stamp 115)
wait_for_preview_stamp "$stamp115" 10 || fail "preview did not process first loop end"
param_before=$(ros2 param get /detector minimum_fill 2>&1)
append_cmd_output "ros2 param get /detector minimum_fill（改参前）" "$param_before"
grep -q "0.58" <<<"$param_before" || fail "baseline minimum_fill is not 0.58 before the change"
param_set=$(ros2 param set /detector minimum_fill 1.0 2>&1)
append_cmd_output "ros2 param set /detector minimum_fill 1.0" "$param_set"
param_after=$(ros2 param get /detector minimum_fill 2>&1)
append_cmd_output "ros2 param get /detector minimum_fill（改参后）" "$param_after"
grep -q "1.0" <<<"$param_after" || fail "minimum_fill did not become 1.0"
wait_for_source_frame 312 40 || fail "did not reach third-loop frame 80"
stamp312=$(source_stamp 312)
wait_for_preview_stamp "$stamp312" 10 || fail "preview did not process third-loop frame 80"
# 第二圈的第 80 帧（196）可能正好落在改参生效的瞬间，不作为判据；
# 再等第 4 圈的第 80 帧（428），保证它在 ros2 param get 确认 1.0 之后才被处理。
wait_for_source_frame 428 40 || fail "did not reach fourth-loop frame 80"
stamp428=$(source_stamp 428)
wait_for_preview_stamp "$stamp428" 10 || fail "preview did not process fourth-loop frame 80"
sleep 1
stop_bg "$RUNTIME_PID" 20 runtime || fail "runtime launch did not stop"
RUNTIME_PID=""
wait_nodes_empty 15 || fail "nodes remain after runtime"

STEP="runtime table"
runtime_table=$(python3 - <<'PY'
import csv
trace = "runs/task02_runtime"
frames = {}
with open(f"{trace}/source.csv", newline="") as source:
    for row in csv.DictReader(source):
        frames[int(row["frame"])] = int(row["stamp_ns"])
detections = {}
with open(f"{trace}/preview.csv", newline="") as source:
    for row in csv.DictReader(source):
        detections[int(row["stamp_ns"])] = int(row["detections"])
print("| frame | stamp_ns | detections |")
print("| --- | --- | --- |")
values = {}
for frame in (80, 312, 428):
    stamp = frames[frame]
    value = detections.get(stamp)
    values[frame] = value
    print(f"| {frame} | {stamp} | {value} |")
if values != {80: 1, 312: 0, 428: 0}:
    raise SystemExit(f"unexpected detections: {values}")
PY
)
append_cmd_output "python3 - <<'PY' (parse source.csv/preview.csv)" "$runtime_table"
{
  echo "frame 80 是第一圈素材第 80 帧；312/428 是第三、四圈的全局播放帧号（每圈 116 帧）。改参在第一圈结束后进行，并用 ros2 param get 确认 1.0 生效后才继续取样，因此 80 为改参前、312/428 为改参后；第二圈的第 80 帧（196）可能正好落在改参生效瞬间，不作为判据。"
  echo
} >>"$EVIDENCE"

STEP="final check"
wait_nodes_empty 15 || fail "nodes remain after verification"
{
  echo
  echo "PASS: task 2 verification complete"
  echo
} >>"$EVIDENCE"
echo "PASS: task 2 verification complete"
echo "  evidence: submission/task02-evidence.md"
