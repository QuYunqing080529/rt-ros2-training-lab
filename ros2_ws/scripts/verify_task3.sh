#!/usr/bin/env bash
# Reproduce Task 3 snapshot service and review action evidence.
set -Eeo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
cd "$ROOT"

source /opt/ros/jazzy/setup.bash
source "$ROOT/ros2_ws/install/setup.bash"
export ROS_DOMAIN_ID="${ROS_DOMAIN_ID:-42}"

RUNS="$ROOT/runs"
SUBMISSION="$ROOT/submission"
EVIDENCE="$SUBMISSION/task03-evidence.md"
SNAP_DIR="$RUNS/task03_snapshots"
LAUNCH_LOG="$RUNS/task03_launch.log"

LAUNCH_CMD="ros2 launch ball_vision ball_pipeline.launch.py video:=$ROOT/assets/clip_a.mp4 paused:=true snapshot_input:=true review:=true snapshot_dir:=$SNAP_DIR"
REVIEW_FULL_CMD="ros2 run ball_vision review_client $ROOT/assets/reference_bag --start-frame 75 --frame-count 30"
REVIEW_CANCEL_CMD="ros2 run ball_vision review_client $ROOT/assets/reference_bag --start-frame 15 --frame-count 90 --cancel-after 0.5"

WRAPPER='import os,signal,sys
try:
    os.setsid()
except OSError:
    pass
signal.signal(signal.SIGINT, signal.SIG_DFL)
os.execvp(sys.argv[1], sys.argv[1:])'

LAUNCH_PID=""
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
  [[ -n "$LAUNCH_PID" ]] && stop_bg "$LAUNCH_PID" 20 launch
  exit "$rc"
}
trap cleanup EXIT
trap 'rc=$?; echo "FAIL: step ${STEP} exited with ${rc}" >&2; exit "$rc"' ERR

mkdir -p "$RUNS" "$SUBMISSION"
rm -rf "$SNAP_DIR"
rm -f "$LAUNCH_LOG"
: >"$EVIDENCE"

STEP="preflight"
nodes=$(ros2 node list 2>&1 || true)
if [[ -n "$nodes" ]]; then
  printf 'Existing nodes:\n%s\n' "$nodes" >&2
  fail "ros2 node list is not empty on ROS_DOMAIN_ID=$ROS_DOMAIN_ID"
fi

{
  echo "# Task 3 evidence"
  echo
  echo "由 \`ros2_ws/scripts/verify_task3.sh\` 自动生成。"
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

STEP="launch"
start_bg "$LAUNCH_LOG" ros2 launch ball_vision ball_pipeline.launch.py \
  video:="$ROOT/assets/clip_a.mp4" paused:=true snapshot_input:=true \
  review:=true snapshot_dir:="$SNAP_DIR"
LAUNCH_PID=$BG_PID
wait_for_log "$LAUNCH_LOG" "STATS" 30 || fail "preview did not start"
wait_for_node /preview 15 || fail "preview node did not appear"
wait_for_node /review 15 || fail "review node did not appear"
launch_out=$(cat "$LAUNCH_LOG")
append_cmd_output "$LAUNCH_CMD" "$launch_out"

STEP="snapshot failure without image"
{
  echo "## 2. 场景 A：无缓存图时服务失败"
  echo
} >>"$EVIDENCE"
a_rc=0
a_out=$(python3 - <<'PY'
import sys
import rclpy
from rclpy.node import Node
from std_srvs.srv import Trigger

rclpy.init()
node = Node("snapshot_failure_probe")
client = node.create_client(Trigger, "/preview/save_snapshot")
try:
    if not client.wait_for_service(timeout_sec=10):
        print("service unavailable")
        sys.exit(2)
    future = client.call_async(Trigger.Request())
    rclpy.spin_until_future_complete(node, future, timeout_sec=10)
    response = future.result()
    if response is None:
        print("no service response")
        sys.exit(2)
    print(f"success={response.success}")
    print(f"message={response.message}")
    ok = (not response.success) and ("no debug image" in response.message)
finally:
    node.destroy_node()
    rclpy.try_shutdown()
sys.exit(0 if ok else 1)
PY
) || a_rc=$?
append_cmd_output "python3 (snapshot failure probe)" "$a_out"
append_rc "snapshot failure probe" "$a_rc"
[[ "$a_rc" == "0" ]] || fail "scenario A did not fail with the expected message"
grep -Fq "success=False" <<<"$a_out" || fail "scenario A response was not success=False"
grep -Fq "no debug image" <<<"$a_out" || fail "scenario A message did not mention missing image"

STEP="snapshot on detected frame"
{
  echo "## 3. 场景 B：检出帧保存快照"
  echo
} >>"$EVIDENCE"
unpause_out=$(ros2 param set /video_source paused false 2>&1)
append_cmd_output "ros2 param set /video_source paused false" "$unpause_out"
b_rc=0
b_out=$(python3 - <<'PY'
import re
import sys
import time
from pathlib import Path

import cv2
import numpy as np
import rclpy
from rclpy.node import Node
from std_srvs.srv import Trigger
from vision_msgs.msg import Detection2DArray

latest = None


def receive(msg):
    global latest
    latest = msg


rclpy.init()
node = Node("snapshot_detected_probe")
node.create_subscription(Detection2DArray, "/ball/detection", receive, 10)
client = node.create_client(Trigger, "/preview/save_snapshot")
last_attempt = None
try:
    if not client.wait_for_service(timeout_sec=10):
        print("service unavailable")
        sys.exit(2)
    deadline = time.monotonic() + 20
    while time.monotonic() < deadline:
        rclpy.spin_once(node, timeout_sec=0.1)
        msg = latest
        if msg is None or not msg.detections:
            continue
        # 只接受完整落在画面内、四周留边的框，避免快照里检测圈被画面边缘截断。
        margin, min_size = 8.0, 24.0
        usable = False
        for det in msg.detections:
            cx = det.bbox.center.position.x
            cy = det.bbox.center.position.y
            half_w = det.bbox.size_x / 2.0
            half_h = det.bbox.size_y / 2.0
            if (cx - half_w >= margin and cy - half_h >= margin
                    and cx + half_w <= 416 - margin and cy + half_h <= 300 - margin
                    and min(det.bbox.size_x, det.bbox.size_y) >= min_size):
                usable = True
                break
        if not usable:
            continue
        trigger_stamp = msg.header.stamp.sec * 10**9 + msg.header.stamp.nanosec
        if trigger_stamp == last_attempt:
            continue
        last_attempt = trigger_stamp
        future = client.call_async(Trigger.Request())
        rclpy.spin_until_future_complete(node, future, timeout_sec=5)
        response = future.result()
        if response is None:
            print(f"CALL trigger_stamp_ns={trigger_stamp} no response")
            continue
        print(f"CALL trigger_stamp_ns={trigger_stamp} detections={len(msg.detections)} "
              f"success={response.success} message={response.message}")
        if not response.success:
            continue
        match = re.match(r"^(\S+) stamp_ns=(\d+) frame_id=(.*)$", response.message)
        if match is None:
            print("bad response format")
            continue
        path = Path(match.group(1))
        snapshot_stamp = int(match.group(2))
        frame_id = match.group(3)
        if snapshot_stamp != trigger_stamp:
            print(f"STAMP_MISMATCH snapshot={snapshot_stamp} trigger={trigger_stamp}")
            continue
        if not path.name.startswith(f"snapshot_{trigger_stamp}_"):
            print(f"FILENAME_STAMP_MISMATCH path={path.name} trigger={trigger_stamp}")
            continue
        image = cv2.imread(str(path))
        if image is None:
            print(f"IMAGE_OPEN_FAILED path={path}")
            continue
        height, width = image.shape[:2]
        green = ((image[:, :, 1] > 200) &
                 (image[:, :, 0] < 80) &
                 (image[:, :, 2] < 80)).astype(np.uint8)
        green_pixels = int(green.sum())
        _, _, stats, _ = cv2.connectedComponentsWithStats(green, connectivity=8)
        components = [
            (int(s[2]), int(s[3]), int(s[4]))
            for s in stats[1:]
            if int(s[4]) >= 50 and int(s[2]) > 10 and int(s[3]) > 10
        ]
        print(f"IMAGE path={path} width={width} height={height} "
              f"green_pixels={green_pixels} valid_components={len(components)}")
        if (width, height) != (416, 300) or green_pixels <= 100 or not components:
            print("IMAGE_CHECK_FAILED")
            sys.exit(1)
        print(f"SNAPSHOT_OK stamp_ns={snapshot_stamp} trigger_stamp_ns={trigger_stamp} "
              f"frame_id={frame_id}")
        sys.exit(0)
    print("timeout waiting for a matching non-empty detection")
    sys.exit(1)
finally:
    node.destroy_node()
    rclpy.try_shutdown()
PY
) || b_rc=$?
append_cmd_output "python3 (snapshot detected-frame probe)" "$b_out"
append_rc "snapshot detected-frame probe" "$b_rc"
[[ "$b_rc" == "0" ]] || fail "scenario B snapshot/pixel checks failed"
grep -Fq "SNAPSHOT_OK" <<<"$b_out" || fail "scenario B did not report SNAPSHOT_OK"
grep -Fq "success=True" <<<"$b_out" || fail "scenario B service did not succeed"
pause_out=$(ros2 param set /video_source paused true 2>&1)
append_cmd_output "ros2 param set /video_source paused true" "$pause_out"

STEP="full review"
{
  echo "## 4. 场景 C：完整复查"
  echo
} >>"$EVIDENCE"
c_rc=0
c_out=$(ros2 run ball_vision review_client "$ROOT/assets/reference_bag" \
  --start-frame 75 --frame-count 30 2>&1) || c_rc=$?
append_cmd_output "$REVIEW_FULL_CMD" "$c_out"
append_rc "full review" "$c_rc"
[[ "$c_rc" == "0" ]] || fail "full review client exited with $c_rc"
grep -Fq "Status: SUCCEEDED" <<<"$c_out" || fail "full review did not succeed"
grep -Fq "frames=30" <<<"$c_out" || fail "full review did not process 30 frames"
grep -Fq "Feedback: 10 frames" <<<"$c_out" || fail "missing 10-frame feedback"
grep -Fq "Feedback: 20 frames" <<<"$c_out" || fail "missing 20-frame feedback"
grep -Fq "Feedback: 30 frames" <<<"$c_out" || fail "missing 30-frame feedback"

STEP="cancel review"
{
  echo "## 5. 场景 D：取消复查"
  echo
} >>"$EVIDENCE"
d_rc=0
d_out=$(ros2 run ball_vision review_client "$ROOT/assets/reference_bag" \
  --start-frame 15 --frame-count 90 --cancel-after 0.5 2>&1) || d_rc=$?
append_cmd_output "$REVIEW_CANCEL_CMD" "$d_out"
append_rc "cancel review" "$d_rc"
[[ "$d_rc" == "0" ]] || fail "cancel review client exited with $d_rc"
grep -Fq "Status: CANCELED" <<<"$d_out" || fail "cancel review did not report CANCELED"
grep -Fq "partial" <<<"$d_out" || fail "cancel review message did not mention partial"
cancel_frames=$(sed -nE 's/.*frames=([0-9]+).*/\1/p' <<<"$d_out" | tail -1)
[[ -n "$cancel_frames" ]] || fail "cancel review did not report frames_processed"
[[ "$cancel_frames" -lt 90 ]] || fail "cancel review processed all 90 frames"

{
  echo "取消帧数随取消时机变化：本次 ${cancel_frames} 帧；不同次运行会在 20 出头浮动，"
  echo "因此判据是“小于请求的 90 帧且 message 标 partial”，不是某个固定帧数。"
  echo
} >>"$EVIDENCE"

STEP="snapshot with subscription disabled"
{
  echo "## 6. 场景 E：snapshot_input 未开启时的失败应答"
  echo
} >>"$EVIDENCE"
stop_bg "$LAUNCH_PID" 20 launch || fail "main launch did not stop before disabled probe"
LAUNCH_PID=""
wait_nodes_empty 15 || fail "nodes remain before disabled-subscription probe"
DISABLED_LOG="$RUNS/task03_disabled_launch.log"
DISABLED_CMD="ros2 launch ball_vision ball_pipeline.launch.py video:=$ROOT/assets/clip_a.mp4 paused:=true snapshot_input:=false snapshot_dir:=$SNAP_DIR"
start_bg "$DISABLED_LOG" ros2 launch ball_vision ball_pipeline.launch.py \
  video:="$ROOT/assets/clip_a.mp4" paused:=true snapshot_input:=false snapshot_dir:="$SNAP_DIR"
DISABLED_PID=$BG_PID
wait_for_log "$DISABLED_LOG" "STATS" 30 || fail "disabled-subscription launch did not start"
wait_for_node /preview 15 || fail "preview node did not appear for disabled probe"
e_rc=0
e_out=$(python3 - <<'PY'
import sys
import rclpy
from rclpy.node import Node
from std_srvs.srv import Trigger

rclpy.init()
node = Node("snapshot_disabled_probe")
client = node.create_client(Trigger, "/preview/save_snapshot")
ok = False
try:
    if not client.wait_for_service(timeout_sec=10):
        print("service unavailable")
        sys.exit(2)
    future = client.call_async(Trigger.Request())
    rclpy.spin_until_future_complete(node, future, timeout_sec=10)
    response = future.result()
    if response is None:
        print("no service response")
        sys.exit(2)
    print(f"success={response.success}")
    print(f"message={response.message}")
    ok = (not response.success) and ("snapshot_input is disabled" in response.message)
finally:
    node.destroy_node()
    rclpy.try_shutdown()
sys.exit(0 if ok else 1)
PY
) || e_rc=$?
append_cmd_output "python3 (snapshot disabled probe)" "$e_out"
append_rc "snapshot disabled probe" "$e_rc"
grep -Fq "success=False" <<<"$e_out" || fail "scenario E response was not success=False"
grep -Fq "snapshot_input is disabled" <<<"$e_out" || fail "scenario E message did not mention disabled subscription"
[[ "$e_rc" == "0" ]] || fail "scenario E exited with $e_rc"
stop_bg "$DISABLED_PID" 20 disabled || fail "disabled-subscription launch did not stop"
wait_nodes_empty 15 || fail "nodes remain after disabled probe"

STEP="cleanup"
stop_bg "$LAUNCH_PID" 20 launch || fail "launch did not stop"
LAUNCH_PID=""
wait_nodes_empty 15 || fail "nodes remain after verification"
{
  echo
  echo "PASS: task 3 verification complete"
  echo
} >>"$EVIDENCE"
echo "PASS: task 3 verification complete"
echo "  evidence: submission/task03-evidence.md"
