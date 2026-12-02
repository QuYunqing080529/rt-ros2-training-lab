#!/usr/bin/env python3
"""Export reference frames from an MCAP bag and inspect detection messages.

Frame numbers are mapped to header stamps with assets/reference_frames.csv;
timestamps are never recomputed from a frame rate.
"""
import argparse
import csv
from pathlib import Path

import cv2
from cv_bridge import CvBridge
import rosbag2_py
from rclpy.serialization import deserialize_message
from sensor_msgs.msg import Image
from vision_msgs.msg import Detection2DArray

IMAGE_TOPIC = "/camera/image_raw"
DETECTION_TOPIC = "/ball/detection"
REPO_ROOT = Path(__file__).resolve().parents[2]
DEFAULT_CSV = REPO_ROOT / "assets/reference_frames.csv"
DEFAULT_OUT = REPO_ROOT / "submission/task01-frames"


def frames_type(value):
    frames = []
    for item in value.split(","):
        item = item.strip()
        if not item:
            continue
        try:
            frame = int(item)
        except ValueError as error:
            raise argparse.ArgumentTypeError(f"invalid frame {item!r}") from error
        if frame < 0:
            raise argparse.ArgumentTypeError(f"frame must be non-negative: {frame}")
        if frame not in frames:
            frames.append(frame)
    if not frames:
        raise argparse.ArgumentTypeError("provide at least one frame")
    return frames


def read_stamps(path):
    try:
        source = path.open(newline="")
    except OSError as error:
        raise SystemExit(f"cannot read frame table {path}: {error}") from error
    with source:
        rows = csv.DictReader(source)
        if rows.fieldnames is None or not {"frame", "stamp_ns"} <= set(rows.fieldnames):
            raise SystemExit(f"{path}: expected frame,stamp_ns columns")
        stamps = {}
        for row in rows:
            try:
                stamps[int(row["frame"])] = int(row["stamp_ns"])
            except (TypeError, ValueError) as error:
                raise SystemExit(f"{path}: invalid row {row}") from error
    return stamps


def open_reader(uri):
    reader = rosbag2_py.SequentialReader()
    reader.open(rosbag2_py.StorageOptions(uri=str(uri), storage_id="mcap"),
                rosbag2_py.ConverterOptions("", ""))
    return reader


def header_stamp_ns(message):
    return message.header.stamp.sec * 1_000_000_000 + message.header.stamp.nanosec


def display_path(path):
    resolved = path.resolve()
    try:
        return str(resolved.relative_to(REPO_ROOT))
    except ValueError:
        return str(resolved)


def boxes_of(message):
    return [
        (det.bbox.center.position.x, det.bbox.center.position.y,
         det.bbox.size_x, det.bbox.size_y)
        for det in message.detections
    ]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("bag", type=Path, help="MCAP bag directory or file")
    parser.add_argument("--frames", type=frames_type, default=frames_type("80,94,104"))
    parser.add_argument("--out", type=Path, default=DEFAULT_OUT)
    parser.add_argument("--csv", type=Path, default=DEFAULT_CSV)
    parser.add_argument("--detections", type=Path,
                        help="separate MCAP bag containing /ball/detection")
    parser.add_argument("--draw", action="store_true",
                        help="draw detection boxes onto frame_XXX_marked.png")
    args = parser.parse_args()

    if args.draw and args.detections is None:
        raise SystemExit("--draw requires --detections <bag>")
    if not args.bag.exists():
        raise SystemExit(f"bag not found: {args.bag}")
    stamps = read_stamps(args.csv)
    requested = args.frames
    out = args.out
    out.mkdir(parents=True, exist_ok=True)

    target_stamps = {stamps[frame] for frame in requested if frame in stamps}
    frame_by_stamp = {stamps[frame]: frame for frame in requested if frame in stamps}

    bridge = CvBridge()
    exported = {}
    source_frame_ids = set()
    image_count = 0
    detection_count = 0
    reader = open_reader(args.bag)
    reader.set_filter(rosbag2_py.StorageFilter(topics=[IMAGE_TOPIC, DETECTION_TOPIC]))
    while reader.has_next():
        topic, data, _ = reader.read_next()
        if topic == DETECTION_TOPIC:
            detection_count += 1
            continue
        if topic != IMAGE_TOPIC:
            continue
        image_count += 1
        message = deserialize_message(data, Image)
        source_frame_ids.add(message.header.frame_id)
        stamp = header_stamp_ns(message)
        if stamp not in target_stamps:
            continue
        frame = frame_by_stamp[stamp]
        if frame in exported:
            print(f"[WARN] frame={frame} stamp_ns={stamp}: duplicate image, keeping first")
            continue
        path = out / f"frame_{frame:03d}.png"
        image = bridge.imgmsg_to_cv2(message, desired_encoding="bgr8")
        if not cv2.imwrite(str(path), image):
            raise SystemExit(f"failed to write {path}")
        exported[frame] = (stamp, path, message.header.frame_id)
        print(f"[OK] frame={frame} stamp_ns={stamp} -> {display_path(path)}")

    if len(source_frame_ids) > 1:
        raise SystemExit(
            f"ERROR: {IMAGE_TOPIC} has inconsistent header.frame_id values: "
            f"{sorted(source_frame_ids)}"
        )

    missing_images = 0
    for frame in requested:
        if frame in exported:
            continue
        missing_images += 1
        if frame in stamps:
            print(f"[MISSING] frame={frame} stamp_ns={stamps[frame]}: "
                  f"no {IMAGE_TOPIC} message in {args.bag}")
        else:
            print(f"[MISSING] frame={frame}: no row in {args.csv}")

    missing_detections = 0
    if args.detections is not None:
        if not args.detections.exists():
            print(f"[ERROR] detection bag not found: {args.detections}")
            missing_detections = len(requested)
        else:
            found = {}
            detection_frame_ids = set()
            reader = open_reader(args.detections)
            reader.set_filter(rosbag2_py.StorageFilter(topics=[DETECTION_TOPIC]))
            while reader.has_next():
                _, data, _ = reader.read_next()
                message = deserialize_message(data, Detection2DArray)
                detection_frame_ids.add(message.header.frame_id)
                stamp = header_stamp_ns(message)
                if stamp in target_stamps and stamp not in found:
                    found[stamp] = message
            if len(detection_frame_ids) > 1:
                raise SystemExit(
                    f"ERROR: {DETECTION_TOPIC} in {args.detections} has inconsistent "
                    f"header.frame_id values: {sorted(detection_frame_ids)}"
                )
            if detection_frame_ids and source_frame_ids and detection_frame_ids != source_frame_ids:
                raise SystemExit(
                    f"ERROR: frame_id mismatch: {IMAGE_TOPIC}={sorted(source_frame_ids)}, "
                    f"{DETECTION_TOPIC}={sorted(detection_frame_ids)}"
                )
            for frame in requested:
                if frame not in stamps:
                    print(f"frame={frame} -> no row in {args.csv}")
                    missing_detections += 1
                    continue
                stamp = stamps[frame]
                message = found.get(stamp)
                if message is None:
                    print(f"frame={frame} stamp_ns={stamp} -> message missing")
                    missing_detections += 1
                    continue
                print(f"frame={frame} stamp_ns={stamp} "
                      f"detections={len(message.detections)} boxes={boxes_of(message)}")

            if args.draw:
                for frame in requested:
                    if frame not in exported or frame not in stamps:
                        continue
                    stamp = stamps[frame]
                    message = found.get(stamp)
                    if message is None:
                        continue
                    _, path, _ = exported[frame]
                    image = cv2.imread(str(path))
                    if image is None:
                        raise SystemExit(f"failed to read {path}")
                    for det in message.detections:
                        center = det.bbox.center.position
                        half_width = det.bbox.size_x / 2
                        half_height = det.bbox.size_y / 2
                        x1 = round(center.x - half_width)
                        y1 = round(center.y - half_height)
                        x2 = round(center.x + half_width)
                        y2 = round(center.y + half_height)
                        cv2.rectangle(image, (x1, y1), (x2, y2), (0, 255, 0), 2)
                    marked = path.with_name(f"frame_{frame:03d}_marked.png")
                    if not cv2.imwrite(str(marked), image):
                        raise SystemExit(f"failed to write {marked}")
                    print(f"[MARKED] frame={frame} -> {display_path(marked)}")

    manifest = out / "frames.csv"
    with manifest.open("w", newline="") as output:
        writer = csv.writer(output, lineterminator="\n")
        writer.writerow(["frame", "stamp_ns", "path", "frame_id"])
        for frame in requested:
            if frame in exported:
                stamp, path, frame_id = exported[frame]
                writer.writerow([frame, stamp, display_path(path), frame_id])
    print(f"[MANIFEST] {display_path(manifest)}")
    print(f"[STATS] {IMAGE_TOPIC} messages={image_count}, "
          f"{DETECTION_TOPIC} messages={detection_count}")
    print(f"Exported {len(exported)}/{len(requested)} frames to {display_path(out)}")
    return 1 if missing_images or missing_detections else 0


if __name__ == "__main__":
    raise SystemExit(main())
