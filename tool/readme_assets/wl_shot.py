#!/usr/bin/env python3
"""Launch Wanderlust on the booted iOS 27 Simulator with dart-defines and screenshot it.

Usage: wl_shot.py NAME [KEY=VAL ...]   e.g. wl_shot.py light_feed WL_DARK=false WL_SCROLL=860
"""
import os
import re
import subprocess
import sys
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
OUT = WORK_DIR / "shots"
OUT.mkdir(parents=True, exist_ok=True)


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
name = sys.argv[1]
defines = [f"--dart-define={a}" for a in sys.argv[2:]]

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
        *defines,
    ],
    cwd=str(EXAMPLE_DIR),
    stdout=subprocess.PIPE,
    stderr=subprocess.STDOUT,
    stdin=subprocess.PIPE,
    text=True,
    bufsize=1,
)
ok = False
for line in p.stdout:
    s = line.strip()
    if "Flutter run key commands" in s or "A Dart VM Service" in s:
        time.sleep(float(os.environ.get("WL_WAIT", "4.5")))
        subprocess.run(
            ["xcrun", "simctl", "io", udid, "screenshot", str(OUT / f"{name}.png")],
            check=False,
        )
        print("CAPTURED", name, flush=True)
        ok = True
        break
    if "Error:" in s or "Exception" in s or "RenderFlex" in s:
        print("LOG:", s, flush=True)
try:
    p.stdin.write("q\n")
    p.stdin.flush()
    p.wait(timeout=8)
except Exception:
    p.kill()
print("OK" if ok else "FAILED", flush=True)
