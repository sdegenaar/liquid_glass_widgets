#!/usr/bin/env python3
"""Record the scripted Wanderlust tour (WL_REEL) on the booted iOS 27 Simulator."""
import os
import re
import signal
import subprocess
import time
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]
EXAMPLE_DIR = REPO_ROOT / "example"
WORK_DIR = Path(
    os.environ.get(
        "README_ASSETS_WORK_DIR",
        str(REPO_ROOT / "build" / "readme_assets"),
    )
)
OUT = WORK_DIR / "reels"
OUT.mkdir(parents=True, exist_ok=True)
mp4 = OUT / "motion_reel.mp4"
DURATION = float(os.environ.get("REEL_SECONDS", "18"))


def detect_booted_udid() -> str:
    if os.environ.get("SIM_UDID"):
        return os.environ["SIM_UDID"]
    out = subprocess.check_output(
        ["xcrun", "simctl", "list", "devices", "booted"], text=True
    )
    m = re.search(r"\(([0-9A-Fa-f-]{36})\)\s+\(Booted\)", out)
    if not m:
        raise RuntimeError("No booted iOS Simulator found.")
    return m.group(1)


udid = detect_booted_udid()
subprocess.run(
    [
        "xcrun",
        "simctl",
        "status_bar",
        udid,
        "override",
        "--time",
        "9:41",
        "--dataNetwork",
        "wifi",
        "--wifiMode",
        "active",
        "--wifiBars",
        "3",
        "--cellularMode",
        "active",
        "--cellularBars",
        "4",
        "--batteryState",
        "charged",
        "--batteryLevel",
        "100",
    ],
    check=False,
)

p = subprocess.Popen(
    [
        "flutter",
        "run",
        "-d",
        udid,
        "-t",
        "lib/wanderlust/wanderlust_demo.dart",
        "--no-devtools",
        "--dart-define=WL_REEL=true",
        "--dart-define=WL_TIP=false",
    ],
    cwd=str(EXAMPLE_DIR),
    stdout=subprocess.PIPE,
    stderr=subprocess.STDOUT,
    stdin=subprocess.PIPE,
    text=True,
    bufsize=1,
)
rec = None
for line in p.stdout:
    s = line.strip()
    if "A Dart VM Service" in s or "Flutter run key commands" in s:
        rec = subprocess.Popen(
            [
                "xcrun",
                "simctl",
                "io",
                udid,
                "recordVideo",
                "--codec=h264",
                "--force",
                str(mp4),
            ],
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
        )
        print("recording...", flush=True)
        time.sleep(DURATION)
        rec.send_signal(signal.SIGINT)
        try:
            rec.wait(timeout=15)
        except Exception:
            rec.kill()
        print("RECORDED", mp4, flush=True)
        break
    if "Error:" in s or "RenderFlex" in s:
        print("LOG:", s, flush=True)
try:
    p.stdin.write("q\n")
    p.stdin.flush()
    p.wait(timeout=8)
except Exception:
    p.kill()
print("OK" if rec else "FAILED", flush=True)
