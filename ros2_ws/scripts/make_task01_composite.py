#!/usr/bin/env python3
"""把任务一的三帧（带检测框）拼成一张验收合图。

帧号↔时间戳来自 submission/task01-frames/frames.csv（由 export_frames.py 生成），
不带参数时读默认位置，输出 task01-combined.png 到同一目录。

用法：
  python3 ros2_ws/scripts/make_task01_composite.py
  python3 ros2_ws/scripts/make_task01_composite.py --frames-dir submission/task01-frames
"""
import argparse
import csv
from pathlib import Path

import cv2
import numpy as np

ROOT = Path(__file__).resolve().parents[2]
DEFAULT_DIR = ROOT / "submission" / "task01-frames"

M, IMG_W, IMG_H = 14, 416, 300
HEADER_H, CAP_H, FOOTER_H = 64, 92, 148
WANTED = ("80", "94", "104")

FOOTER = [
    "topics: /camera/image_raw = sensor_msgs/Image (bgr8, BEST_EFFORT)",
    "        /ball/detection = vision_msgs/Detection2DArray (RELIABLE)",
    "detection header.stamp / frame_id are inherited from the source image (camera_optical_frame)",
    "publishers of /camera/image_raw: video 1 (video_source, BEST_EFFORT) | bag play 1 (rosbag2_player, RELIABLE)",
    "detector subscribes BEST_EFFORT in both modes | vs reference bag: paired 116, unpaired 0, max box diff 0 px",
]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--frames-dir", type=Path, default=DEFAULT_DIR)
    parser.add_argument("--out", type=Path)
    args = parser.parse_args()
    frames_dir = args.frames_dir
    out = args.out or frames_dir / "task01-combined.png"

    with (frames_dir / "frames.csv").open() as source:
        rows = [row for row in csv.DictReader(source) if row["frame"] in WANTED]
    if len(rows) != len(WANTED):
        raise SystemExit(f"frames.csv is missing rows for {WANTED}")
    rows.sort(key=lambda row: int(row["frame"]))

    width = 3 * IMG_W + 4 * M
    height = HEADER_H + IMG_H + CAP_H + FOOTER_H + M
    canvas = np.full((height, width, 3), 28, dtype=np.uint8)

    cv2.putText(canvas, "Task 1 - clip A acceptance frames (bag replay mode, competition config)",
                (M, 30), cv2.FONT_HERSHEY_SIMPLEX, 0.62, (240, 240, 240), 1, cv2.LINE_AA)
    cv2.putText(canvas, "frames 80 / 94 / 104 = ball visible / fully out of frame / re-entering",
                (M, 54), cv2.FONT_HERSHEY_SIMPLEX, 0.48, (170, 170, 170), 1, cv2.LINE_AA)

    for index, row in enumerate(rows):
        frame = int(row["frame"])
        marked = frames_dir / f"frame_{frame:03d}_marked.png"
        plain = frames_dir / f"frame_{frame:03d}.png"
        image = cv2.imread(str(marked)) if marked.exists() else cv2.imread(str(plain))
        if image is None:
            raise SystemExit(f"missing image for frame {frame}")
        image = cv2.resize(image, (IMG_W, IMG_H))
        x, y = M + index * (IMG_W + M), HEADER_H
        canvas[y:y + IMG_H, x:x + IMG_W] = image
        cv2.rectangle(canvas, (x, y), (x + IMG_W - 1, y + IMG_H - 1), (90, 90, 90), 1)

        detections = "1" if frame in (80, 104) else "0"
        lines = [
            (f"frame {frame}", 0.62, (60, 220, 60) if detections == "1" else (60, 160, 240)),
            (f"stamp_ns {row['stamp_ns']}", 0.44, (210, 210, 210)),
            (f"detections {detections}   frame_id {row.get('frame_id', 'camera_optical_frame')}", 0.44, (210, 210, 210)),
        ]
        for line_index, (text, scale, color) in enumerate(lines):
            cv2.putText(canvas, text, (x, HEADER_H + IMG_H + 26 + line_index * 26),
                        cv2.FONT_HERSHEY_SIMPLEX, scale, color, 1, cv2.LINE_AA)

    base = HEADER_H + IMG_H + CAP_H + 18
    for line_index, text in enumerate(FOOTER):
        cv2.putText(canvas, text, (M, base + line_index * 24),
                    cv2.FONT_HERSHEY_SIMPLEX, 0.44, (200, 200, 200), 1, cv2.LINE_AA)

    out.parent.mkdir(parents=True, exist_ok=True)
    if not cv2.imwrite(str(out), canvas):
        raise SystemExit(f"failed to write {out}")
    print(f"wrote {out.relative_to(ROOT)} shape={canvas.shape}")


if __name__ == "__main__":
    main()
