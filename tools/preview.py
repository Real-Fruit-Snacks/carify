"""Verify the shipped preview or regenerate it from four isolated FFmpeg conversions."""

import argparse
import filecmp
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import xml.etree.ElementTree as ET

from fontTools.ttLib import TTFont

ROOT = Path(__file__).resolve().parents[1]
DOCS = ROOT / "docs"
TARGET = DOCS / "runs.js"
PREFIX = "window.carifyRuns = "
SAMPLES = [
    ("road-trip.mkv", "1920x1080", "libx265", "ac3", 6),
    ("cartoons.mkv", "1280x720", "libx264", "ac3", 6),
    ("phone-video.mp4", "1080x1920", "libx264", "aac", 2),
    ("dashcam.mp4", "1280x720", "libx264", "aac", 2),
]


def require(condition, reason):
    if not condition:
        raise SystemExit(f"[x] {reason}")


def run(folder, *command):
    env = dict(os.environ, NO_COLOR="1", CARIFY_USB_DIR="MOVIES", AV_LOG_FORCE_NOCOLOR="1")
    result = subprocess.run(command, cwd=folder, env=env, capture_output=True,
                            encoding="utf-8", errors="replace", timeout=120)
    require(result.returncode == 0, result.stderr[-1200:])
    return result


def streams(folder, name):
    info = json.loads(run(folder, "ffprobe", "-v", "error", "-of", "json", "-show_streams", name).stdout)
    video, audio = info["streams"]
    return dict(width=video["width"], height=video["height"], video=video["codec_name"],
                depth=10 if video["pix_fmt"] == "yuv420p10le" else 8,
                audio=audio["codec_name"], channels=audio["channels"])


def record():
    bash = Path(os.environ.get("ProgramFiles", "C:/Program Files")) / "Git/bin/bash.exe"
    shell = str(bash) if os.name == "nt" and bash.exists() else shutil.which("bash")
    require(shell, "Install Bash or Git for Windows to regenerate the examples.")
    results = []
    with tempfile.TemporaryDirectory(prefix="carify-preview-") as work:
        folder = Path(work)
        volume = folder / "MOVIES"
        volume.mkdir()
        for name, frame, encoder, audio, channels in SAMPLES:
            opts = (["-pix_fmt", "yuv420p10le", "-x265-params", "pools=2:log-level=error"]
                    if encoder == "libx265" else ["-pix_fmt", "yuv420p", "-profile:v", "high"])
            run(folder, "ffmpeg", "-nostdin", "-hide_banner", "-v", "error",
                "-f", "lavfi", "-i", f"testsrc2=size={frame}:rate=24:duration=2",
                "-f", "lavfi", "-i", "sine=frequency=440:sample_rate=48000:duration=2",
                "-c:v", encoder, "-preset", "veryfast", *opts, "-c:a", audio, "-ac", str(channels), name)
            carify = [shell, (ROOT / "carify").as_posix()]
            output = Path(name).stem + "-car.mp4"
            plan = run(folder, *carify, "--dry-run", name)
            require(not (folder / output).exists() and not (volume / output).exists(), "Dry run wrote a file")
            converted = run(folder, *carify, name)
            require(filecmp.cmp(folder / output, volume / output, shallow=False), "USB sample differs")
            decisions = [line for line in plan.stderr.splitlines()
                         if re.match(r"^\[(i|ok)\] (Video|Audio) ", line)]
            require(len(decisions) == 2 and all(line in converted.stderr for line in decisions),
                    f"Plan and conversion differ for {name}")
            results.append(dict(name=name, output=output, before=streams(folder, name),
                                after=streams(folder, output), plan=decisions))
            print(f"[ok] {name} converted and copied to a temporary folder")
    return results


def serialize(runs):
    return PREFIX + json.dumps(runs, indent=2) + ";\n"


def verify():
    source = TARGET.read_text(encoding="utf-8")
    require(source.startswith(PREFIX) and source.endswith(";\n"), "Malformed sample data")
    items = json.loads(source[len(PREFIX):-2])
    require([row["name"] for row in items] == [s[0] for s in SAMPLES], "Unexpected examples")
    for row in items:
        out = row["after"]
        require(out["video"] == "h264" and out["depth"] == 8 and out["audio"] == "aac"
                and out["channels"] == 2 and out["width"] <= 1280 and out["height"] <= 720,
                f"Unexpected conversion for {row['name']}")
    for path in [DOCS / "icon.svg", *sorted((DOCS / "assets").glob("*.svg"))]:
        require(ET.parse(path).getroot().tag.endswith("svg"), f"Invalid SVG in {path.name}")
    for mode in ("dark", "light"):
        artwork = (DOCS / "assets" / f"cover-{mode}.svg").read_text(encoding="utf-8")
        require("prefers-reduced-motion" in artwork, f"Missing motion preference in {mode} cover")
        flock = ET.fromstring(artwork).find(".//{*}g[@class='birds']")
        require(flock is not None and len(flock.findall("{*}path")) == 5, f"Check the {mode} flock")
    for stem, size in [("cover-dark-still", (1200, 560)), ("cover-light-still", (1200, 560)),
                       ("social-dark", (1280, 640)), ("phone-still", (406, 720))]:
        image = (DOCS / "assets" / f"{stem}.png").read_bytes()
        require(image.startswith(b"\x89PNG\r\n\x1a\n") and
                tuple(int.from_bytes(image[i:i + 4], "big") for i in (16, 20)) == size, f"Invalid {stem} export")
    for mode in ("dark", "light"):
        image = (DOCS / "assets" / f"afterglow-{mode}-static.webp").read_bytes()
        # A lossy WebP holds its size as two 14-bit numbers behind the frame's start code.
        require(image[:4] == b"RIFF" and image[8:16] == b"WEBPVP8 " and image[23:26] == b"\x9d\x01\x2a" and
                tuple(int.from_bytes(image[i:i + 2], "little") & 0x3FFF for i in (26, 28)) == (1600, 800),
                f"Invalid {mode} background")
    for family in ("big-shoulders-stencil", "albert-sans", "azeret-mono"):
        for subset in ("latin", "latin-ext"):
            path = DOCS / "fonts" / f"{family}-{subset}.woff2"
            with TTFont(path) as font:
                require(font.getBestCmap() and "fvar" in font, f"Invalid variable font in {path.name}")
                if subset == "latin":
                    require(set(map(ord, "CARIFY")).issubset(font.getBestCmap()), f"Missing letters in {path.name}")
    print("[ok] Checked the conversion examples, vector artwork, still exports and six local fonts")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    modes = parser.add_mutually_exclusive_group()
    modes.add_argument("--record", action="store_true", help="rebuild docs/runs.js")
    modes.add_argument("--check", action="store_true", help="compare against fresh conversions without writing")
    args = parser.parse_args()
    if args.record:
        TARGET.write_text(serialize(record()), encoding="utf-8", newline="\n")
    if args.check:
        require(TARGET.read_text(encoding="utf-8") == serialize(record()), "Run tools/preview.py --record")
    verify()
