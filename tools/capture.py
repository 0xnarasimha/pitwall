#!/usr/bin/env python3
"""Render the production QML scene in a private, display-less QuickShell session."""
import os
from pathlib import Path
import subprocess
import tempfile

from render_assets import ROOT, png_size


def sample_catalog(runtime):
    """Give both offscreen tools two pages of apps, independent of the host."""
    data = runtime / "data"
    apps = data / "applications"
    apps.mkdir(parents=True)
    names = ("Archive", "Calculator", "Calendar", "Camera", "Clock", "Contacts",
             "Editor", "Files", "Firefox", "Gallery", "Kitty", "Mail",
             "Maps", "Music", "Notes", "Obsidian", "Paint", "Reader",
             "Settings", "Terminal", "Thunar", "Videos", "Weather", "Zen")
    for name in names:
        entry = f"[Desktop Entry]\nType=Application\nName={name}\nExec=/usr/bin/true\n"
        if name == "Firefox":
            entry += (f"Icon={ROOT / 'assets/cars/sprite.svg'}\nActions=new;\n\n"
                      "[Desktop Action new]\nName=New window\nExec=/usr/bin/true\n")
        (apps / f"{name.lower()}.desktop").write_text(entry, encoding="utf-8")
    return data


def run_offscreen(runtime, entry, timeout, **options):
    env = dict(HOME=str(runtime), PATH=os.environ["PATH"], LANG="C.UTF-8",
               XDG_DATA_HOME=str(sample_catalog(runtime)), XDG_DATA_DIRS=str(runtime/"empty"),
               QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software",
               QT_SCALE_FACTOR="1", XDG_RUNTIME_DIR=str(runtime),
               XDG_STATE_HOME=str(runtime/"state"), **options)
    run = subprocess.run(["dbus-run-session", "--", "qs", "--no-color", "-p", str(ROOT/entry)],
                         env=env, timeout=timeout, text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    print(run.stdout, end="")
    if run.returncode or "WARN scene:" in run.stdout or "ERROR" in run.stdout:
        raise SystemExit(f"QuickShell check failed: {entry}")
    return run.stdout


def capture(runtime):
    # Keep IPC sockets shorter than Linux's 108 byte sockaddr_un limit even
    # when the staged project and the output directory are deeply nested.
    with tempfile.TemporaryDirectory() as ipc:
        run_offscreen(Path(ipc), "review.qml", 20, PITWALL_CAPTURE=str(runtime))
    frames = list(runtime.glob("*.png"))
    if len(frames) != 12:
        raise SystemExit(f"Capture failed: {len(frames)} of 12 frames")
    if any(png_size(path) != (1920, 1080) for path in frames):
        raise SystemExit("Unexpected frame size")
    return frames


if __name__ == "__main__":
    review = ROOT / "review"
    review.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(dir=review) as directory:
        temp = Path(directory)
        for image in capture(temp):
            image.replace(review / image.name)
