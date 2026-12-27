#!/usr/bin/env python3
"""Capture all flagship portfolio stills and motion reels on the booted iOS 27 Simulator.

Outputs raw PNGs into $README_ASSETS_WORK_DIR/shots/ and raw MP4s into
$README_ASSETS_WORK_DIR/reels/ (defaults to the repo-ignored build/readme_assets/).

Usage:
  python3 tool/readme_assets/capture_portfolio.py all
  python3 tool/readme_assets/capture_portfolio.py stills
  python3 tool/readme_assets/capture_portfolio.py reels
  python3 tool/readme_assets/capture_portfolio.py shot ad_day_droplet_merge
"""
import os
import re
import signal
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
SHOTS_DIR = WORK_DIR / "shots"
REELS_DIR = WORK_DIR / "reels"
SHOTS_DIR.mkdir(parents=True, exist_ok=True)
REELS_DIR.mkdir(parents=True, exist_ok=True)


def detect_booted_udid() -> str:
    env_udid = os.environ.get("SIM_UDID")
    if env_udid:
        return env_udid
    out = subprocess.check_output(
        ["xcrun", "simctl", "list", "devices", "booted"], text=True
    )
    m = re.search(r"\(([0-9A-Fa-f-]{36})\)\s+\(Booted\)", out)
    if not m:
        raise RuntimeError(
            "No booted iOS Simulator found. Boot an iOS 27 iPhone Simulator first."
        )
    return m.group(1)


def override_status_bar(udid: str) -> None:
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


# (name, target_rel_to_example, dart_defines, settle_seconds)
STILLS = [
    # --- Wanderlust ---
    ("wl_hero_kyoto", "lib/wanderlust/wanderlust_demo.dart", ["WL_HERO=0"], 4.0),
    (
        "wl_feed_light",
        "lib/wanderlust/wanderlust_demo.dart",
        ["WL_DARK=false", "WL_SCROLL=860"],
        4.0,
    ),
    (
        "wl_sort_dark",
        "lib/wanderlust/wanderlust_demo.dart",
        ["WL_OPEN=sort", "WL_SCROLL=860"],
        4.4,
    ),
    (
        "wl_profile_light",
        "lib/wanderlust/wanderlust_demo.dart",
        ["WL_DARK=false", "WL_SCROLL=860", "WL_OPEN=profile"],
        4.4,
    ),
    (
        "wl_filter_light",
        "lib/wanderlust/wanderlust_demo.dart",
        ["WL_DARK=false", "WL_SCROLL=860", "WL_OPEN=filter"],
        4.4,
    ),
    (
        "wl_detail_tip",
        "lib/wanderlust/wanderlust_demo.dart",
        ["WL_OPEN=detail"],
        4.6,
    ),
    (
        "wl_detail_clean",
        "lib/wanderlust/wanderlust_demo.dart",
        ["WL_OPEN=detail", "WL_TIP=false"],
        4.2,
    ),
    (
        "wl_detail_scrolled",
        "lib/wanderlust/wanderlust_demo.dart",
        ["WL_OPEN=detail", "WL_SEG=1", "WL_SCROLL=620", "WL_TIP=false"],
        4.4,
    ),
    (
        "wl_booking",
        "lib/wanderlust/wanderlust_demo.dart",
        ["WL_OPEN=booking", "WL_TIP=false"],
        4.6,
    ),
    (
        "wl_confirm",
        "lib/wanderlust/wanderlust_demo.dart",
        ["WL_OPEN=confirm", "WL_TIP=false"],
        4.6,
    ),
    (
        "wl_concierge_light",
        "lib/wanderlust/wanderlust_demo.dart",
        ["WL_DARK=false", "WL_OPEN=concierge"],
        4.4,
    ),
    # --- Alabaster Dunes (WWDC Keynote Optics) ---
    (
        "ad_day_clean",
        "lib/demos/alabaster_dunes_demo.dart",
        ["AD_DAYLIGHT=0.0", "AD_CLEAN=true"],
        3.6,
    ),
    (
        "ad_day_droplet_merge",
        "lib/demos/alabaster_dunes_demo.dart",
        [
            "AD_DAYLIGHT=0.0",
            "AD_CLEAN=true",
            "AD_DROPLET=true",
            "AD_ORB_MERGE=true",
        ],
        3.6,
    ),
    (
        "ad_night_clean",
        "lib/demos/alabaster_dunes_demo.dart",
        ["AD_DAYLIGHT=1.0", "AD_CLEAN=true", "AD_DROPLET=true"],
        3.6,
    ),
    (
        "ad_popover",
        "lib/demos/alabaster_dunes_demo.dart",
        ["AD_DAYLIGHT=0.0", "AD_OPEN=popover"],
        4.2,
    ),
    (
        "ad_sheet",
        "lib/demos/alabaster_dunes_demo.dart",
        ["AD_DAYLIGHT=0.0", "AD_OPEN=sheet"],
        4.2,
    ),
    # --- Liquid Timetable (AdaptiveGlass.cutout) ---
    (
        "tt_rest_dark",
        "lib/demos/timetable_liquid_merge_demo.dart",
        ["TT_MODE=dark", "TT_BACKDROP=coral", "TT_SCROLL=0"],
        3.6,
    ),
    (
        "tt_bridge_dark",
        "lib/demos/timetable_liquid_merge_demo.dart",
        ["TT_MODE=dark", "TT_BACKDROP=coral", "TT_SCROLL=92"],
        3.6,
    ),
    (
        "tt_bridge_clear",
        "lib/demos/timetable_liquid_merge_demo.dart",
        ["TT_MODE=clear", "TT_BACKDROP=coral", "TT_SCROLL=92"],
        3.6,
    ),
    (
        "tt_bridge_light",
        "lib/demos/timetable_liquid_merge_demo.dart",
        ["TT_MODE=light", "TT_BACKDROP=coral", "TT_SCROLL=92"],
        3.6,
    ),
    # --- Apple Reference Apps Gallery ---
    ("apple_mail", "lib/apple_mail/apple_mail_demo.dart", ["MAIL_INBOX=true"], 4.2),
    ("apple_music", "lib/apple_music/apple_music_demo.dart", [], 3.8),
    ("apple_podcasts", "lib/apple_podcasts/apple_podcasts_demo.dart", [], 3.8),
    (
        "apple_podcasts_dark",
        "lib/apple_podcasts/apple_podcasts_demo.dart",
        ["POD_DARK=true"],
        3.8,
    ),
    (
        "apple_lockscreen",
        "lib/apple_lockscreen/keypad_lock_screen_demo.dart",
        [],
        3.8,
    ),
    # --- Takt (Braun Timer & Routines) ---
    (
        "takt_timer_light",
        "lib/takt/takt_demo.dart",
        ["TAKT_DARK=false", "TAKT_TAB=0"],
        3.8,
    ),
]

# (name, target_rel_to_example, dart_defines, duration_seconds)
REELS = [
    (
        "motion_reel",
        "lib/wanderlust/wanderlust_demo.dart",
        ["WL_REEL=true", "WL_TIP=false"],
        20.5,
    ),
    (
        "alabaster_dunes_reel",
        "lib/demos/alabaster_dunes_demo.dart",
        ["AD_TOUR=true", "AD_CLEAN=true"],
        18.5,
    ),
    (
        "timetable_merge_reel",
        "lib/demos/timetable_liquid_merge_demo.dart",
        ["TT_REEL=true", "TT_BACKDROP=coral"],
        17.2,
    ),
    (
        "tab_bar_refraction_reel",
        "lib/wanderlust/wanderlust_demo.dart",
        ["WL_DARK=true", "WL_SCROLL=880", "WL_TAB_REEL=true"],
        18.8,
    ),
    (
        "takt_tab_bar_reel",
        "lib/takt/takt_demo.dart",
        ["TAKT_DARK=false", "TAKT_TAB=1", "TAKT_TAB_REEL=true"],
        14.2,
    ),
]


def capture_still(
    udid: str, name: str, target: str, defines: list[str], wait_s: float
) -> bool:
    override_status_bar(udid)
    flags = [f"--dart-define={d}" for d in defines]
    out_png = SHOTS_DIR / f"{name}.png"
    p = subprocess.Popen(
        ["flutter", "run", "-d", udid, "-t", target, "--no-devtools", *flags],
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
            time.sleep(wait_s)
            subprocess.run(
                ["xcrun", "simctl", "io", udid, "screenshot", str(out_png)],
                check=False,
            )
            print(f"CAPTURED {name} -> {out_png}", flush=True)
            ok = True
            break
        if "Error:" in s or "Exception" in s or "RenderFlex" in s:
            print(f"[{name}] LOG: {s}", flush=True)
    try:
        p.stdin.write("q\n")
        p.stdin.flush()
        p.wait(timeout=8)
    except Exception:
        p.kill()
    return ok


def capture_reel(
    udid: str, name: str, target: str, defines: list[str], duration_s: float
) -> bool:
    override_status_bar(udid)
    flags = [f"--dart-define={d}" for d in defines]
    out_mp4 = REELS_DIR / f"{name}.mp4"
    p = subprocess.Popen(
        ["flutter", "run", "-d", udid, "-t", target, "--no-devtools", *flags],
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
                    str(out_mp4),
                ],
                stdout=subprocess.PIPE,
                stderr=subprocess.STDOUT,
            )
            print(f"RECORDING {name} ({duration_s}s)...", flush=True)
            time.sleep(duration_s)
            rec.send_signal(signal.SIGINT)
            try:
                rec.wait(timeout=15)
            except Exception:
                rec.kill()
            print(f"RECORDED {name} -> {out_mp4}", flush=True)
            ok = True
            break
        if "Error:" in s or "Exception" in s or "RenderFlex" in s:
            print(f"[{name}] LOG: {s}", flush=True)
    try:
        p.stdin.write("q\n")
        p.stdin.flush()
        p.wait(timeout=8)
    except Exception:
        p.kill()
    return ok


def main() -> int:
    mode = sys.argv[1] if len(sys.argv) > 1 else "all"
    udid = detect_booted_udid()
    print(f"Using booted Simulator: {udid}", flush=True)
    print(f"Work dir: {WORK_DIR}", flush=True)

    failed = []
    if mode == "shot":
        wanted = set(sys.argv[2:])
        for name, target, defines, wait_s in STILLS:
            if name in wanted:
                if not capture_still(udid, name, target, defines, wait_s):
                    failed.append(name)
    elif mode == "reel":
        wanted = set(sys.argv[2:])
        for name, target, defines, dur in REELS:
            if not wanted or name in wanted:
                if not capture_reel(udid, name, target, defines, dur):
                    failed.append(name)
    else:
        if mode in ("all", "stills"):
            for name, target, defines, wait_s in STILLS:
                if not capture_still(udid, name, target, defines, wait_s):
                    failed.append(name)
        if mode in ("all", "reels"):
            for name, target, defines, dur in REELS:
                if not capture_reel(udid, name, target, defines, dur):
                    failed.append(name)

    if failed:
        print("FAILED:", ", ".join(failed), flush=True)
        return 1
    print("ALL CAPTURES SUCCEEDED", flush=True)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
