#!/usr/bin/env python3
"""Puts the accent color in the Cove style, for the parts that Plasma draws itself (selections, tray pop-ups).
usage: accent.py '#RRGGBB'"""
import os, re, subprocess, sys
from pathlib import Path

if len(sys.argv) != 2 or not re.fullmatch(r"#[0-9A-Fa-f]{6}", sys.argv[1]): sys.exit("usage: accent.py '#RRGGBB'")
rgb = [int(sys.argv[1][i:i + 2], 16) for i in (1, 3, 5)]
linear = [c / 12.92 if c <= .04045 else ((c + .055) / 1.055) ** 2.4 for c in (v / 255 for v in rgb)]
on_accent = "16,19,26" if sum(a * b for a, b in zip((.2126, .7152, .0722), linear)) > .4 else "255,255,255"
accent, darker = ",".join(map(str, rgb)), ",".join(str(round(v * .65)) for v in rgb)

path = Path(os.environ.get("XDG_DATA_HOME") or Path.home() / ".local/share") / "plasma/desktoptheme/cove/colors"
if not path.is_file(): sys.exit(0)
old, group, out = path.read_text(), "", []
for line in old.splitlines():
    if line.startswith("["): group = line
    key = line.partition("=")[0]
    if group == "[Colors:Selection]":
        if key == "BackgroundNormal": line = f"{key}={accent}"
        elif key == "BackgroundAlternate": line = f"{key}={darker}"
        elif key in ("ForegroundNormal", "ForegroundActive", "ForegroundLink"): line = f"{key}={on_accent}"
    elif key in ("ForegroundActive", "ForegroundLink", "ForegroundVisited", "ForegroundPositive"): line = f"{key}={accent}"
    if key in ("DecorationFocus", "DecorationHover"): line = f"{key}={accent}"
    out.append(line)
new = "\n".join(out) + "\n"
if new != old:
    tmp = path.with_name("colors.new")
    tmp.write_text(new)
    tmp.replace(path)
    # Asks Plasma to read its colors again. Without an answer they change at the next login.
    subprocess.run(["dbus-send", "--session", "--type=signal", "/KGlobalSettings", "org.kde.KGlobalSettings.notifyChange", "int32:0", "int32:0"], check=False)
