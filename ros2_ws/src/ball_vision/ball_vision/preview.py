import os
from pathlib import Path
from time import monotonic_ns

import cv2
import rclpy
from cv_bridge import CvBridge
from rclpy.node import Node
from sensor_msgs.msg import Image
from std_srvs.srv import Trigger
from vision_msgs.msg import Detection2DArray

from .trace import Trace, image_qos, stamp_ns


class Preview(Node):
    def __init__(self):
        super().__init__("preview")
        self.max_age = self.declare_parameter("valid_age_ms", 100.0).value
        self.loss_ns = int(self.declare_parameter("stream_timeout_s", 0.5).value * 1e9)
        self.live = self.declare_parameter("use_live_age", True).value
        trace_dir = self.declare_parameter("trace_dir", "").value
        self.trace = Trace(trace_dir, "preview", ["stamp_ns", "receive_ns", "age_ms", "detections"])
        self.received = 0
        self.valid = 0
        self.detected = 0
        self.last_seen = None
        self.last_stamp = None
        self.state = "WAITING"
        self.snapshot_input = self.declare_parameter("snapshot_input", False).value
        self.snapshot_dir = Path(self.declare_parameter("snapshot_dir", "runs/snapshots").value)
        self.snapshot_seq = 0
        self.bridge = CvBridge()
        self.create_subscription(Detection2DArray, "/ball/detection", self.receive, 10)
        self.latest_debug_image = None
        if self.snapshot_input:
            self.create_subscription(Image, "/ball/debug_image", self.cache_image, image_qos(1))
        self.create_service(Trigger, "/preview/save_snapshot", self.save_snapshot)
        self.create_timer(0.025, self.check_timeout)
        self.create_timer(1.0, self.report)

    def save_snapshot(self, _request, response):
        if not self.snapshot_input:
            response.success = False
            response.message = "snapshot_input is disabled; restart preview with snapshot_input:=true"
            return response
        message = self.latest_debug_image
        if message is None:
            response.success = False
            response.message = "no debug image received yet; unpause /video_source and retry"
            return response

        stamp = stamp_ns(message.header)
        frame_id = message.header.frame_id
        try:
            self.snapshot_dir.mkdir(parents=True, exist_ok=True)
        except OSError as error:
            response.success = False
            response.message = f"failed to create snapshot directory {self.snapshot_dir}: {error}"
            return response

        path = None
        while path is None:
            seq = self.snapshot_seq
            self.snapshot_seq += 1
            candidate = self.snapshot_dir / f"snapshot_{stamp}_{seq:06d}.png"
            try:
                fd = os.open(candidate, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o644)
                os.close(fd)
                path = candidate
            except FileExistsError:
                continue
            except OSError as error:
                response.success = False
                response.message = f"failed to create snapshot path {candidate}: {error}"
                return response

        try:
            image = self.bridge.imgmsg_to_cv2(message, desired_encoding="bgr8")
            if not cv2.imwrite(str(path), image):
                raise OSError("cv2.imwrite returned False")
        except Exception as error:
            path.unlink(missing_ok=True)
            response.success = False
            response.message = f"failed to write snapshot {path}: {error}"
            return response

        absolute = path.resolve()
        response.success = True
        response.message = f"{absolute} stamp_ns={stamp} frame_id={frame_id}"
        self.get_logger().info(
            f"Saved snapshot {absolute} stamp_ns={stamp} frame_id={frame_id}"
        )
        return response

    def announce(self, state):
        if self.state != state:
            self.state = state
            self.get_logger().info(f"STATE {state}")

    def receive(self, msg):
        received_ns = self.get_clock().now().nanoseconds
        self.last_seen = monotonic_ns()
        self.last_stamp = stamp_ns(msg.header)
        age = (received_ns - self.last_stamp) / 1e6 if self.live else None
        self.trace.write(self.last_stamp, received_ns, age, len(msg.detections))
        self.received += 1
        if age is not None and age > self.max_age:
            self.announce("STALE")
            return
        self.valid += 1
        self.detected += int(bool(msg.detections))
        self.announce("DETECTED" if msg.detections else "NO_DETECTION")

    def check_timeout(self):
        if self.last_seen is None:
            return
        if monotonic_ns() - self.last_seen >= self.loss_ns:
            self.announce("STREAM_LOST")
        elif self.live and (self.get_clock().now().nanoseconds - self.last_stamp) / 1e6 > self.max_age:
            self.announce("STALE")

    def report(self):
        self.get_logger().info(
            f"STATS received={self.received} valid={self.valid} detected={self.detected}"
        )

    def cache_image(self, message):
        self.latest_debug_image = message


def main():
    rclpy.init()
    node = Preview()
    try:
        rclpy.spin(node)
    except (KeyboardInterrupt, rclpy.executors.ExternalShutdownException):
        pass
    finally:
        node.trace.close()
        node.destroy_node()
        rclpy.try_shutdown()
