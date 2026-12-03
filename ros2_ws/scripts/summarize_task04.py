#!/usr/bin/env python3
"""Aggregate three task 4 benchmark summaries into the metrics CSV."""
import argparse
import csv
import re
from pathlib import Path

COLUMNS = [
    "片段", "策略", "订阅深度", "结果有效期_ms", "源端发布帧数", "处理帧数",
    "跳过帧数", "预览收到结果数", "有效结果数", "结果年龄P95_ms",
    "原图入包帧数", "原图缺录帧数", "是否满足预览要求", "是否满足复盘要求",
]


def read_summary(path, policy):
    with path.open(newline="") as source:
        rows = list(csv.DictReader(source))
    if len(rows) != 1:
        raise SystemExit(f"{path}: expected one summary row, got {len(rows)}")
    row = rows[0]
    if row.get("policy") != policy:
        raise SystemExit(f"{path}: policy={row.get('policy')!r}, expected {policy!r}")
    return row


def subscription_depth(path):
    launch = path.parent / "launch.log"
    try:
        text = launch.read_text(errors="replace")
    except OSError as error:
        raise SystemExit(f"{launch}: cannot read launch log: {error}") from error
    match = re.search(r"subscription_depth=(\d+)", text)
    if match is None:
        raise SystemExit(f"{launch}: subscription_depth not found")
    return match.group(1)


def row_for(label, policy, path):
    data = read_summary(path, policy)
    received = int(data["received"])
    valid = int(data["valid_results"])
    over = int(data["over_valid_age"])
    raw_missing = int(data["raw_missing"])
    raw_recorded = int(data["raw_recorded"])
    published = int(data["published"])
    # 与 verify_task4.sh / repeat_task04.sh 同一判据：P95 <= 有效期，且至少 95% 的结果在有效期内。
    p95 = float(data["age_p95_ms"])
    valid_age = float(data["valid_age_ms"])
    ratio = (valid / received) if received else 0.0
    preview_ok = p95 <= valid_age and ratio >= 0.95
    review_ok = raw_missing == 0
    preview_text = "是" if preview_ok else (
        f"否（P95 {p95:g} ms，有效 {valid}/{received}={ratio:.2%}）"
    )
    review_text = "是" if review_ok else (
        f"否（raw_missing={raw_missing}, raw_recorded={raw_recorded}/{published}）"
    )
    return {
        "片段": label,
        "策略": policy,
        "订阅深度": subscription_depth(path),
        "结果有效期_ms": data["valid_age_ms"],
        "源端发布帧数": data["published"],
        "处理帧数": data["processed"],
        "跳过帧数": data["skipped"],
        "预览收到结果数": data["received"],
        "有效结果数": data["valid_results"],
        "结果年龄P95_ms": data["age_p95_ms"],
        "原图入包帧数": data["raw_recorded"],
        "原图缺录帧数": data["raw_missing"],
        "是否满足预览要求": preview_text,
        "是否满足复盘要求": review_text,
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("a_fifo", type=Path)
    parser.add_argument("a_latest", type=Path)
    parser.add_argument("b_latest", type=Path)
    parser.add_argument("--out", type=Path,
                        default=Path(__file__).resolve().parents[2] / "submission/task04-metrics.csv")
    args = parser.parse_args()

    rows = [
        row_for("A", "fifo", args.a_fifo),
        row_for("A", "latest", args.a_latest),
        row_for("B", "latest", args.b_latest),
    ]
    args.out.parent.mkdir(parents=True, exist_ok=True)
    with args.out.open("w", newline="") as output:
        writer = csv.DictWriter(output, fieldnames=COLUMNS, lineterminator="\n")
        writer.writeheader()
        writer.writerows(rows)
    print(f"Wrote {len(rows)} rows to {args.out}")
    for row in rows:
        print(", ".join(f"{key}={row[key]}" for key in COLUMNS))


if __name__ == "__main__":
    raise SystemExit(main())
