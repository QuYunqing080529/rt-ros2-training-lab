#!/usr/bin/env bash
# Reproduce Task 1 evidence: video source mode, bag source mode, frame export.
set -Eeo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
cd "$ROOT"

source /opt/ros/jazzy/setup.bash
source "$ROOT/ros2_ws/install/setup.bash"
export ROS_DOMAIN_ID="${ROS_DOMAIN_ID:-42}"

RUNS="$ROOT/runs"
SUBMISSION="$ROOT/submission"
FRAMES="$SUBMISSION/task01-frames"
EVIDENCE="$SUBMISSION/task01-evidence.md"
VIDEO_LOG="$RUNS/verify_video_launch.log"
BAG_LOG="$RUNS/verify_bag_launch.log"
RECORD_LOG="$RUNS/verify_record.log"
PLAY_LOG="$RUNS/verify_play.log"
EXPORT_LOG="$RUNS/verify_export.log"
COMPARE_LOG="$RUNS/verify_compare.log"
REPLAY_BAG="$RUNS/verify_replay_results"

CONFIG="$ROOT/ros2_ws/install/share/ball_vision/config/competition.yaml"
VIDEO_CMD="ros2 launch ball_vision ball_pipeline.launch.py config:=$CONFIG video:=\"\$PWD/assets/clip_a.mp4\""
BAG_CMD="ros2 launch ball_vision ball_pipeline.launch.py config:=$CONFIG use_video_source:=false use_live_age:=false"
RECORD_CMD='ros2 bag record -s mcap -o runs/verify_replay_results --topics /ball/detection'
PLAY_CMD='ros2 bag play assets/reference_bag --topics /camera/image_raw --rate 0.5 --delay 3'
EXPORT_CMD='python3 ros2_ws/scripts/export_frames.py assets/reference_bag --frames 80,94,104 --out submission/task01-frames --detections runs/verify_replay_results --draw'
COMPARE_CMD='python3 ros2_ws/scripts/compare_replay.py assets/reference_bag runs/verify_replay_results'

# Background shells may inherit SIGINT=SIG_IGN. Reset it before exec, and make
# the process its own group so a stop request also reaches ros2 launch children.
WRAPPER='import os,signal,sys
try:
    os.setsid()
except OSError:
    pass
signal.signal(signal.SIGINT, signal.SIG_DFL)
os.execvp(sys.argv[1], sys.argv[1:])'

VIDEO_PID=""
BAG_PID=""
RECORD_PID=""
PLAY_PID=""
STEP="setup"

fail() {
  echo "FAIL: $*" >&2
  exit 1
}

is_running() {
  local pid=$1 stat
  stat=$(ps -o stat= -p "$pid" 2>/dev/null | tr -d ' ')
  [[ -n "$stat" && "$stat" != Z* ]]
}

start_bg() {
  local log=$1
  shift
  python3 -c "$WRAPPER" "$@" >"$log" 2>&1 &
  BG_PID=$!
}

stop_bg() {
  local pid=$1 timeout=$2 name=$3 allow_kill=${4:-1}
  local pgid i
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
  if [[ "$allow_kill" == "1" ]]; then
    if [[ "$pgid" == "$pid" ]]; then
      kill -KILL -- "-$pid" 2>/dev/null || true
    else
      kill -KILL "$pid" 2>/dev/null || true
    fi
    wait "$pid" 2>/dev/null || LAST_WAIT_RC=$?
  fi
  return 1
}

wait_pid() {
  local pid=$1 timeout=$2 stat i
  for ((i = 0; i < timeout * 10; i++)); do
    stat=$(ps -o stat= -p "$pid" 2>/dev/null | tr -d ' ' || true)
    if [[ -z "$stat" || "$stat" == Z* ]]; then
      LAST_WAIT_RC=0
      wait "$pid" 2>/dev/null || LAST_WAIT_RC=$?
      return 0
    fi
    sleep 0.1
  done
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

wait_for_topic_info() {
  local timeout=$1 out="" i
  for ((i = 0; i < timeout * 10; i++)); do
    out=$(ros2 topic info -v /camera/image_raw 2>&1 || true)
    if [[ "$out" != *"Unknown topic"* ]] && grep -q 'Subscription count: 1' <<<"$out"; then
      printf '%s\n' "$out"
      return 0
    fi
    sleep 0.2
  done
  printf '%s\n' "$out"
  return 1
}

wait_for_publisher() {
  local node=$1 timeout=$2 out="" i
  for ((i = 0; i < timeout * 10; i++)); do
    out=$(ros2 topic info -v /camera/image_raw 2>&1 || true)
    if [[ "$out" == *"Publisher count: 1"* && "$out" == *"Node name: $node"* ]]; then
      printf '%s\n' "$out"
      return 0
    fi
    sleep 0.2
  done
  printf '%s\n' "$out"
  return 1
}

pub_count() {
  printf '%s\n' "$1" | awk -F': ' '/^Publisher count:/{print $2; exit}'
}

pub_node() {
  printf '%s\n' "$1" | awk '
    /^Publisher count:/ { in_publisher = 1; next }
    /^Subscription count:/ { in_publisher = 0 }
    in_publisher && /^Node name:/ { print $3; exit }
  '
}

pub_endpoints() {
  printf '%s\n' "$1" | grep -c 'Endpoint type: PUBLISHER' || true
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
  if [[ -n "$PLAY_PID" ]]; then
    stop_bg "$PLAY_PID" 10 "bag play" 1
  fi
  if [[ -n "$RECORD_PID" ]]; then
    stop_bg "$RECORD_PID" 30 "bag record" 0
  fi
  if [[ -n "$BAG_PID" ]]; then
    stop_bg "$BAG_PID" 20 "bag launch" 1
  fi
  if [[ -n "$VIDEO_PID" ]]; then
    stop_bg "$VIDEO_PID" 20 "video launch" 1
  fi
  exit "$rc"
}
trap cleanup EXIT
trap 'rc=$?; echo "FAIL: step ${STEP} exited with ${rc}" >&2; exit "$rc"' ERR

mkdir -p "$RUNS" "$SUBMISSION"
rm -rf "$REPLAY_BAG"
rm -f "$VIDEO_LOG" "$BAG_LOG" "$RECORD_LOG" "$PLAY_LOG" "$EXPORT_LOG" "$COMPARE_LOG"
: >"$EVIDENCE"

STEP="preflight"
nodes=$(ros2 node list 2>&1 || true)
if [[ -n "$nodes" ]]; then
  printf 'Existing nodes:\n%s\n' "$nodes" >&2
  fail "ros2 node list is not empty on ROS_DOMAIN_ID=$ROS_DOMAIN_ID"
fi

{
  echo "# Task 1 evidence"
  echo
  echo "由 \`ros2_ws/scripts/verify_task1.sh\` 自动生成。"
  echo
  echo "## 1. 环境"
  echo
} >>"$EVIDENCE"
append_cmd_output "git rev-parse HEAD" "$(git rev-parse HEAD)"
append_cmd_output "git describe --always --dirty" "$(git describe --always --dirty)"
code_diff=$(git diff --stat HEAD -- ':!submission')
append_cmd_output "git diff --stat HEAD -- ':!submission'" "$code_diff"
if [[ -z "$code_diff" ]]; then
  code_clean="yes"
else
  code_clean="no"
fi
{
  echo "code_worktree_clean=${code_clean}（依据上面的 \`git diff --stat HEAD -- ':!submission'\` 是否为空）"
  echo
} >>"$EVIDENCE"
append_cmd_output "git status --short" "$(git status --short)"
{
  echo "说明：本文件生成时会被改写，因此 \`git status --short\` 会显示它自身被修改；判断代码工作区是否干净请看上面 \`git diff --stat HEAD -- ':!submission'\` 是否为空。"
  echo
} >>"$EVIDENCE"
append_cmd_output "printenv ROS_DISTRO" "$(printenv ROS_DISTRO)"
append_cmd_output "printenv ROS_DOMAIN_ID" "$(printenv ROS_DOMAIN_ID)"
{
  echo '```bash'
  echo 'colcon build --merge-install --symlink-install'
  echo '```'
  echo
} >>"$EVIDENCE"

STEP="video mode"
{
  echo "## 2. 视频模式"
  echo
  echo "### 启动命令"
  echo
  echo '```bash'
  echo "$VIDEO_CMD"
  echo '```'
  echo
} >>"$EVIDENCE"
start_bg "$VIDEO_LOG" ros2 launch ball_vision ball_pipeline.launch.py config:="$CONFIG" "video:=$ROOT/assets/clip_a.mp4"
VIDEO_PID=$BG_PID
wait_for_log "$VIDEO_LOG" "STATS" 30 || fail "video launch did not reach STATS"
sleep 0.5

video_nodes=$(ros2 node list 2>&1 || true)
video_info=$(ros2 topic info -v /camera/image_raw 2>&1 || true)
video_pub_summary=$(printf '%s\n' "$video_info" | awk '
  /^Publisher count:/ { print; in_publisher = 1; next }
  /^Subscription count:/ { in_publisher = 0 }
  in_publisher && /^Node name:/ { print }
')
video_endpoint_count=$(pub_endpoints "$video_info")
video_pub_count=$(pub_count "$video_info")
video_pub_node=$(pub_node "$video_info")

append_cmd_output "ros2 node list" "$video_nodes"
append_cmd_output "ros2 topic info -v /camera/image_raw" "$video_info"
append_cmd_output "ros2 topic info -v /camera/image_raw | awk '/^Publisher count:/{print; p=1; next} /^Subscription count:/{p=0} p && /^Node name:/{print}'" "$video_pub_summary"
append_cmd_output "ros2 topic info -v /camera/image_raw | grep -c 'Endpoint type: PUBLISHER'" "$video_endpoint_count"

[[ "$video_pub_count" == "1" ]] || fail "video mode Publisher count=$video_pub_count, expected 1"
[[ "$video_pub_node" == "video_source" ]] || fail "video mode publisher node='$video_pub_node', expected video_source"
[[ "$video_endpoint_count" == "1" ]] || fail "video mode publisher endpoint count=$video_endpoint_count, expected 1"
grep -qx '/video_source' <<<"$video_nodes" || fail "video mode node list lacks /video_source"

stop_bg "$VIDEO_PID" 20 "video launch" 1 || fail "video launch did not stop"
video_launch_rc=$LAST_WAIT_RC
append_rc "video launch" "$video_launch_rc"
[[ "$video_launch_rc" == "0" ]] || fail "video launch exited with $video_launch_rc"
VIDEO_PID=""
wait_nodes_empty 15 || fail "nodes remain after video mode"

STEP="bag mode"
{
  echo "## 3. 录包模式"
  echo
  echo "### 启动命令"
  echo
  echo '```bash'
  echo "$BAG_CMD"
  echo '```'
  echo
  echo "### 回放命令"
  echo
  echo '```bash'
  echo "$RECORD_CMD"
  echo "$PLAY_CMD"
  echo '```'
  echo
} >>"$EVIDENCE"
start_bg "$BAG_LOG" ros2 launch ball_vision ball_pipeline.launch.py config:="$CONFIG" use_video_source:=false use_live_age:=false
BAG_PID=$BG_PID
wait_for_log "$BAG_LOG" "STATS" 30 || fail "bag launch did not reach STATS"
bag_pre_info=$(wait_for_topic_info 20) || fail "bag mode topic info never appeared"
sleep 0.5

bag_pre_nodes=$(ros2 node list 2>&1 || true)
bag_pre_count=$(pub_count "$bag_pre_info")
bag_pre_endpoints=$(pub_endpoints "$bag_pre_info")

append_cmd_output "ros2 node list" "$bag_pre_nodes"
append_cmd_output "ros2 topic info -v /camera/image_raw" "$bag_pre_info"
append_cmd_output "ros2 topic info -v /camera/image_raw | grep -c 'Endpoint type: PUBLISHER'" "$bag_pre_endpoints"

[[ "$bag_pre_count" == "0" ]] || fail "bag mode pre-play Publisher count=$bag_pre_count, expected 0"
[[ "$bag_pre_endpoints" == "0" ]] || fail "bag mode pre-play publisher endpoint count=$bag_pre_endpoints, expected 0"
if grep -qx '/video_source' <<<"$bag_pre_nodes"; then
  fail "/video_source is present in bag mode node list"
fi

start_bg "$RECORD_LOG" ros2 bag record -s mcap -o "$REPLAY_BAG" --topics /ball/detection
RECORD_PID=$BG_PID
wait_for_log "$RECORD_LOG" "Subscribed to topic '/ball/detection'" 30 || fail "bag record did not subscribe"
# Discovery is logged before DDS endpoints necessarily match; without this
# settle time the first frames of the bag can be published before recording.
sleep 2

start_bg "$PLAY_LOG" ros2 bag play assets/reference_bag --topics /camera/image_raw --rate 0.5 --delay 3
PLAY_PID=$BG_PID
bag_play_info=$(wait_for_publisher rosbag2_player 20) || fail "rosbag2_player never published /camera/image_raw"
sleep 3

bag_play_nodes=$(ros2 node list 2>&1 || true)
bag_play_count=$(pub_count "$bag_play_info")
bag_play_node=$(pub_node "$bag_play_info")
bag_play_endpoints=$(pub_endpoints "$bag_play_info")

append_cmd_output "ros2 node list" "$bag_play_nodes"
append_cmd_output "ros2 topic info -v /camera/image_raw" "$bag_play_info"
append_cmd_output "ros2 topic info -v /camera/image_raw | awk '/^Publisher count:/{print; p=1; next} /^Subscription count:/{p=0} p && /^Node name:/{print}'" "$(printf '%s\n' "$bag_play_info" | awk '
  /^Publisher count:/ { print; in_publisher = 1; next }
  /^Subscription count:/ { in_publisher = 0 }
  in_publisher && /^Node name:/ { print }
')"
append_cmd_output "ros2 topic info -v /camera/image_raw | grep -c 'Endpoint type: PUBLISHER'" "$bag_play_endpoints"

[[ "$bag_play_count" == "1" ]] || fail "bag play Publisher count=$bag_play_count, expected 1"
[[ "$bag_play_node" == "rosbag2_player" ]] || fail "bag play publisher node='$bag_play_node', expected rosbag2_player"
[[ "$bag_play_endpoints" == "1" ]] || fail "bag play publisher endpoint count=$bag_play_endpoints, expected 1"
if grep -qx '/video_source' <<<"$bag_play_nodes"; then
  fail "/video_source is present while replaying the bag"
fi

depth_line=$(grep -m1 'subscription_depth' "$BAG_LOG" 2>/dev/null || true)
append_cmd_output "grep -m1 'subscription_depth' runs/verify_bag_launch.log" "$depth_line"
{
  echo "说明："
  echo
  echo "- 播放期间的 \`/rosbag2_recorder\` 只订阅 \`/ball/detection\`，不发布原图；\`/camera/image_raw\` 的唯一发布者是 \`/rosbag2_player\`。"
  echo "- \`ros2 topic info -v\` 中的 \`History (Depth): UNKNOWN\` 是 CLI 显示限制，真实订阅深度见检测节点启动日志的 \`subscription_depth=10\`。"
  echo
} >>"$EVIDENCE"

wait_pid "$PLAY_PID" 30 || fail "bag play did not finish"
play_rc=$LAST_WAIT_RC
append_rc "bag play" "$play_rc"
[[ "$play_rc" == "0" ]] || fail "bag play exited with $play_rc"
PLAY_PID=""
sleep 2

STEP="stop record"
stop_bg "$RECORD_PID" 30 "bag record" 0 || fail "bag record did not stop after SIGINT; refusing SIGKILL"
record_rc=$LAST_WAIT_RC
append_rc "bag record" "$record_rc"
[[ "$record_rc" == "0" ]] || fail "bag record exited with $record_rc"
RECORD_PID=""
for ((i = 0; i < 100; i++)); do
  [[ -f "$REPLAY_BAG/metadata.yaml" ]] && break
  sleep 0.1
done
[[ -f "$REPLAY_BAG/metadata.yaml" ]] || fail "bag record did not finalize metadata.yaml"

stop_bg "$BAG_PID" 20 "bag launch" 1 || fail "bag launch did not stop"
bag_launch_rc=$LAST_WAIT_RC
append_rc "bag launch" "$bag_launch_rc"
[[ "$bag_launch_rc" == "0" ]] || fail "bag launch exited with $bag_launch_rc"
BAG_PID=""
wait_nodes_empty 15 || fail "nodes remain after bag mode"

STEP="compare replay"
compare_rc=0
compare_out=$(python3 ros2_ws/scripts/compare_replay.py assets/reference_bag "$REPLAY_BAG" 2>&1) || compare_rc=$?
printf '%s\n' "$compare_out" >"$COMPARE_LOG"
[[ "$compare_rc" == "0" ]] || fail "compare_replay.py exited with $compare_rc"
grep -Fq 'Raw stamps without detections messages: original=0, replay=0' "$COMPARE_LOG" || fail "replay detection bag is incomplete"
grep -Fq 'Paired stamps: 116' "$COMPARE_LOG" || fail "compare_replay.py did not report 116 paired stamps"
grep -Fq 'Maximum paired box coordinate/size difference: 0 px' "$COMPARE_LOG" || fail "compare_replay.py reported a nonzero box difference"
grep -Fq 'empty/non-empty mismatches: 0' "$COMPARE_LOG" || fail "compare_replay.py reported empty/non-empty mismatches"

STEP="frame export"
export_rc=0
export_out=$(python3 ros2_ws/scripts/export_frames.py assets/reference_bag --frames 80,94,104 \
  --out submission/task01-frames --detections "$REPLAY_BAG" --draw 2>&1) || export_rc=$?
printf '%s\n' "$export_out" >"$EXPORT_LOG"
[[ "$export_rc" == "0" ]] || fail "export_frames.py exited with $export_rc"

STEP="evidence table"
{
  echo "## 4. 时间戳配对"
  echo
} >>"$EVIDENCE"
append_cmd_output "$COMPARE_CMD" "$compare_out"
append_rc "compare_replay.py" "$compare_rc"
{
  echo "## 5. 三帧证据"
  echo
} >>"$EVIDENCE"
append_cmd_output "$EXPORT_CMD" "$export_out"
append_rc "export_frames.py" "$export_rc"
{
  echo "| frame | stamp_ns | detections | PNG |"
  echo "| --- | --- | --- | --- |"
} >>"$EVIDENCE"
while IFS=, read -r frame stamp path frame_id; do
  frame=${frame%$'\r'}
  stamp=${stamp%$'\r'}
  path=${path%$'\r'}
  frame_id=${frame_id%$'\r'}
  [[ "$frame" == "frame" ]] && continue
  det=$(grep -m1 "^frame=${frame} " "$EXPORT_LOG" | sed -nE 's/.*detections=([0-9]+).*/\1/p' || true)
  printf '| %s | %s | %s | %s |\n' "$frame" "$stamp" "$det" "$path" >>"$EVIDENCE"
done <"$FRAMES/frames.csv"
{
  echo
  echo "PNG 只证明画面；第 94 帧的检测结果以第 5 节 \`--detections\` 的输出为准。"
  echo
  echo "## 6. 复跑命令"
  echo
  echo '```bash'
  echo "$VIDEO_CMD"
  echo '```'
  echo
  echo '```bash'
  echo "$BAG_CMD"
  echo "$PLAY_CMD"
  echo '```'
  echo
  echo '```bash'
  echo 'bash ros2_ws/scripts/verify_task1.sh'
  echo '```'
  echo
} >>"$EVIDENCE"

STEP="final check"
wait_nodes_empty 15 || fail "nodes remain after verification"

echo "PASS: task 1 verification complete"
echo "  evidence: submission/task01-evidence.md"
echo "  frames:   submission/task01-frames/frames.csv"
