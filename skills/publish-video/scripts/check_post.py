#!/usr/bin/env python3
"""Check an exported video before posting, and remember what was posted.

  check_post.py check VIDEO tiktok instagram ...   exit 1 if something needs a decision
  check_post.py record VIDEO tiktok POST_ID        only after the post was created

Uses macOS avmediainfo. The log is ~/Movies/tiktokeditor/posted.jsonl.
"""
import datetime
import json
import pathlib
import re
import subprocess
import sys

LOG = pathlib.Path.home() / "Movies/tiktokeditor/posted.jsonl"
PLATFORMS = ["tiktok", "instagram", "facebook", "youtube"]


def parse(text):
    seconds = re.search(r"Duration: ([\d.]+) seconds", text)
    size = re.search(r"Presentation Dimensions: (\d+) x (\d+)", text)
    if not seconds or not size:
        raise SystemExit("Not a readable video.")
    return {"seconds": float(seconds[1]), "width": int(size[1]), "height": int(size[2]),
            "sound": "'soun'" in text}


def describe(path):
    path = pathlib.Path(path).expanduser().resolve()
    if not path.is_file():
        raise SystemExit(f"No file at {path}")
    text = subprocess.run(["avmediainfo", str(path)], capture_output=True, text=True).stdout
    return {"path": str(path), "bytes": path.stat().st_size, **parse(text)}


def problems(video, platforms):
    found = []
    if abs(video["width"] / video["height"] - 9 / 16) > 0.01:
        found.append(f"{video['width']}x{video['height']} is not 9:16 vertical")
    if not video["sound"]:
        found.append("no sound track")
    if "tiktok" in platforms and video["bytes"] > 1_000_000_000:
        found.append("tiktok: over 1 GB")
    if "youtube" in platforms and video["seconds"] > 180:
        found.append("youtube: over 3 minutes, so it will not be a Short")
    return found


def already_posted(video, platforms, log=LOG):
    """Two exports of one edit differ in a few bytes but keep their size and length."""
    if not log.exists():
        return []
    posts = [json.loads(line) for line in log.read_text().splitlines() if line.strip()]
    return [p for p in posts if p["platform"] in platforms
            and p["bytes"] == video["bytes"] and abs(p["seconds"] - video["seconds"]) < 0.01]


def record(video, platform, post_id, log=LOG):
    entry = {"platform": platform, "post_id": post_id, "path": video["path"], "bytes": video["bytes"],
             "seconds": video["seconds"], "at": datetime.datetime.now().astimezone().isoformat(timespec="seconds")}
    with log.open("a") as handle:
        handle.write(json.dumps(entry) + "\n")


def main(args):
    if len(args) < 3 or args[0] not in ("check", "record"):
        raise SystemExit(__doc__)
    platforms = args[2:] if args[0] == "check" else args[2:3]
    unknown = [p for p in platforms if p not in PLATFORMS]
    if unknown:
        raise SystemExit(f"Unknown platform {unknown[0]}. Use: {', '.join(PLATFORMS)}")
    video = describe(args[1])
    if args[0] == "record":
        if len(args) != 4:
            raise SystemExit(__doc__)
        record(video, args[2], args[3])
        print(f"Recorded {args[2]} post {args[3]}")
        return 0
    print(f"{video['path']}\n{video['width']}x{video['height']}, {video['seconds']:.1f}s, "
          f"{video['bytes'] / 1e6:.1f} MB, {'sound' if video['sound'] else 'silent'}")
    issues = problems(video, platforms)
    issues += [f"{p['platform']}: already posted {p['at']} (post {p['post_id']})" for p in already_posted(video, platforms)]
    for issue in issues:
        print("CHECK", issue)
    if not issues:
        print("OK")
    return 1 if issues else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
