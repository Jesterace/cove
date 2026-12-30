#!/usr/bin/env python3
"""Colors for KDE apps in the look of a Blackbox style, as a normal KDE color scheme.

usage: appcolors.py restore    puts back the colors from before the first style
bbstyle.py does the rest."""
import json, os, re, shutil, subprocess, sys
from pathlib import Path

HOME = Path.home()
CONF = Path(os.environ.get("XDG_CONFIG_HOME") or HOME / ".config")
SCHEMES = Path(os.environ.get("XDG_DATA_HOME") or HOME / ".local/share") / "color-schemes"
STATE = Path(os.environ.get("XDG_STATE_HOME") or HOME / ".local/state") / "cove/appcolors.json"
PREFIX = "CoveBlackbox-"
VERSION = 1  # raise it when the colors below change

# ---------------------------------------------------------------- settings
# What a color scheme writes to kdeglobals: whole groups, and these keys of groups that hold other settings too.
GROUPS = re.compile(r"\[(Colors:|ColorEffects:|WM\])")
KEYS = {"[General]": ("ColorScheme", "ColorSchemeHash", "AccentColor", "accentColorFromWallpaper"), "[KDE]": ("contrast", "frameContrast")}
bare = lambda line: re.split(r"[=\[]", line, maxsplit=1)[0].strip()

def split(text):
    """kdeglobals as a list of [group line, lines]"""
    parts = [["", []]]
    for line in text.splitlines():
        if line.startswith("["): parts.append([line.strip(), []])
        elif line.strip(): parts[-1][1].append(line)
    return parts

def read():
    try: return split((CONF / "kdeglobals").read_text())
    except OSError: return [["", []]]

def snapshot():
    """The part of kdeglobals that a color scheme changes"""
    found = []
    for group, lines in read():
        if GROUPS.match(group): found.append([group, lines])
        elif group in KEYS:
            if kept := [line for line in lines if bare(line) in KEYS[group]]: found.append([group, kept])
    return found

def put(saved):
    """Makes that part of kdeglobals the same as in a snapshot, and leaves the rest alone"""
    parts = [[group, [line for line in lines if bare(line) not in KEYS.get(group, ())]] for group, lines in read() if not GROUPS.match(group)]
    for group, lines in saved:
        same = next((part for part in parts if part[0] == group), None)
        if same: same[1] += lines
        else: parts.append([group, list(lines)])
    file = (CONF / "kdeglobals").resolve()
    new = file.with_name(file.name + ".cove")
    new.write_text("\n".join("\n".join(([group] if group else []) + lines) + "\n" for group, lines in parts if lines))
    if file.exists(): shutil.copymode(file, new)
    new.replace(file)

def setting(key):
    return next((line.split("=", 1)[1].strip() for group, lines in read() if group == "[General]" for line in lines if bare(line) == key and "=" in line), "")

def tell():
    """Asks running apps to read the colors again, like System Settings does"""
    subprocess.run(["dbus-send", "--session", "--type=signal", "/KGlobalSettings", "org.kde.KGlobalSettings.notifyChange", "int32:0", "int32:0"], check=False, stderr=subprocess.DEVNULL)

def switch(name):
    done = subprocess.run(["plasma-apply-colorscheme", name], stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True)
    if done.returncode: raise ValueError(done.stdout.strip() or "plasma-apply-colorscheme failed")

def state():
    """on: the switch. look: "style" for the colors of the Blackbox style, or "blue". before: what to put back."""
    new = {"on": False, "look": "style", "before": None}
    try: return dict(new, **json.loads(STATE.read_text()))
    except (OSError, ValueError): return new

def remember(**changes):
    STATE.parent.mkdir(parents=True, exist_ok=True)
    new = STATE.with_suffix(".new")
    new.write_text(json.dumps(dict(state(), **changes)) + "\n")
    new.replace(STATE)

def ready(): return shutil.which("plasma-apply-colorscheme") is not None
def ours(): return setting("ColorScheme").startswith(PREFIX)

def clean(keep=()):
    for file in SCHEMES.glob(PREFIX + "*.colors"):
        if file.stem not in keep: file.unlink(missing_ok=True)

def restore():
    """Back to the colors from before, unless someone chose other ones in the meantime."""
    before = state()["before"]
    if ours() and before is not None:
        old = next((line.split("=", 1)[1].strip() for group, lines in before["saved"] if group == "[General]" for line in lines if bare(line) == "ColorScheme" and "=" in line), "") or before["name"]
        # This tells everything about the change, also GTK apps. Then the exact settings: they can have been edited by hand.
        try: switch(old)
        except (OSError, ValueError): pass  # that scheme is gone; its colors are in the settings
        put(before["saved"])
        tell()
    if before is not None: remember(before=None)
    if not ours(): clean()

def use(tools, style, mark, asked=True):
    """asked: a style or the switch was chosen just now. If not, colors that were picked in System Settings since then stay."""
    if not state()["on"] or not ready() or (not asked and state()["before"] is not None and not ours()): return
    blue = state()["look"] == "blue"  # the same with every style
    name, now = f"{PREFIX}{'blue' if blue else mark}-{VERSION}", setting("ColorScheme")
    file = SCHEMES / (name + ".colors")
    if not file.is_file():
        SCHEMES.mkdir(parents=True, exist_ok=True)
        new = file.with_suffix(".new")
        new.write_text(pale(tools, name) if blue else scheme(tools, style, name))
        new.replace(file)
    if not ours():
        # Without a name in kdeglobals the desktop's default is in use
        default = subprocess.run(["kreadconfig6", "--file", "kdeglobals", "--group", "General", "--key", "ColorScheme", "--default", "BreezeLight"], stdout=subprocess.PIPE, text=True).stdout.strip()
        remember(before=dict(name=default or "BreezeLight", saved=snapshot()))
    if now != name:
        # An accent color from System Settings would go over the style's colors
        put([[group, [line for line in lines if bare(line) not in ("AccentColor", "accentColorFromWallpaper")]] for group, lines in snapshot()])
        switch(name)
    clean({name})

# ---------------------------------------------------------------- colors
def readable(tools, color, *backs, need=4.5):
    """The color, moved to black or white until it can be read on all of these"""
    end = max((tools.BLACK, tools.WHITE), key=lambda c: min(tools.contrast(c, b) for b in backs))
    return next((c for c in (tools.mix(color, end, t / 20) for t in range(21)) if min(tools.contrast(c, b) for b in backs) >= need), end)

def scheme(tools, style, name):
    mix, contrast, BLACK, WHITE = tools.mix, tools.contrast, tools.BLACK, tools.WHITE
    look = tools.plan(style)
    window = look["under"]
    strong = lambda back: max((BLACK, WHITE), key=lambda c: contrast(c, back))
    dark = strong(window) == WHITE
    clear = lambda color, *backs, need=4.5: readable(tools, color, *backs, need=need)

    view = mix(window, BLACK, .35) if dark else mix(window, WHITE, .8)
    lifted = mix(window, WHITE, .1 if dark else .4)
    own = style.texture("toolbar.button") or style.texture("window.button.focus")
    # Buttons in the style's own color, if it has one that differs from the rest
    button = tools.average(own) if own and contrast(tools.average(own), window) >= 1.3 else lifted
    # Text on buttons looks best in the color that the window has
    near = lambda back, to: next(c for c in (mix(back, to, t / 20) for t in range(21)) if t_ok(c) or c == to)
    t_ok = lambda c: contrast(c, look["ink"]) >= min(4.5, contrast(window, look["ink"]))
    if button == lifted: button = near(button, window)
    chosen = tools.average(look["chosen"])
    accent = look["accent"] if contrast(look["accent"], view) >= 1.8 and contrast(look["accent"], window) >= 1.8 else clear(look["accent"], window, view, need=3)
    active, inactive = tools.titlebars.looks(tools, style)
    groups = {"Window": (window, mix(window, WHITE, .07 if dark else .3), look["ink"]), "View": (view, mix(view, window, .35), look["ink"]),
              "Button": (button, near(mix(button, accent, .3), button), look["ink"]), "Header": (window, mix(window, WHITE, .07 if dark else .3), look["ink"]),
              "Tooltip": (view, window, look["ink"]), "Selection": (chosen, mix(chosen, BLACK, .2), look["chosenInk"]),
              "Complementary": (look["pillBack"], mix(look["pillBack"], BLACK, .2), look["pillInk"])}
    # Only seen with title bars that take their colors from here, such as Breeze
    front, rest = tools.average(active["label"] or active["bar"]), tools.average(inactive["bar"])
    title = re.sub(r"[^\w .,'()&+-]", "", style.name)[:60] or "Blackbox"
    return written(tools, name, title, groups, accent, (front, clear(active["ink"], front), rest, clear(inactive["ink"], rest)))

def pale(tools, name):
    """Pale blue with blue text, after the Claude desktop app as Jesterace has it. Its text color stays as it is there: contrast 3.9 to 4.8."""
    page, side, white, blue, soft = (239, 241, 246), (229, 232, 241), (255, 255, 255), (79, 112, 192), (175, 190, 225)
    deep = tools.mix(blue, tools.BLACK, .45)  # on the selection
    groups = {"Window": (page, side, blue), "View": (white, page, blue), "Button": (side, page, blue), "Header": (side, page, blue), "Tooltip": (white, page, blue),
              "Selection": (soft, tools.mix(soft, page, .35), deep), "Complementary": (side, page, blue)}
    return written(tools, name, "Pale blue", groups, blue, (side, blue, page, tools.mix(blue, page, .2)), focus=(127, 152, 213), need=3.8)

def written(tools, name, title, groups, accent, bars, focus=None, need=4.5):
    """The scheme file. groups: background, other background and text; bars: background and text of the active and of the other title bars"""
    mix, contrast, chosen, chosen_ink = tools.mix, tools.contrast, groups["Selection"][0], groups["Selection"][2]
    out = []
    def group(part, back, other, ink):
        # On the selection the style's own text color stays if it can be read at all
        at = lambda color: readable(tools, color, back, other, need=3 if part == "Selection" else need)
        ink = at(ink)
        link = ink if part == "Selection" else at(accent)
        # Some parts have the text color of the selection on this
        lit = chosen if part == "Selection" or contrast(focus or accent, chosen_ink) < 3 else focus or accent
        entries = dict(BackgroundNormal=back, BackgroundAlternate=other, ForegroundNormal=ink, ForegroundInactive=at(mix(ink, back, .35)), ForegroundActive=link, ForegroundLink=link,
                       ForegroundVisited=at(mix(link, (150, 60, 160), .5)), ForegroundNegative=at((218, 68, 83)), ForegroundNeutral=at((246, 116, 0)), ForegroundPositive=at((39, 174, 96)),
                       DecorationFocus=lit, DecorationHover=lit)
        out.append(f"[Colors:{part}]\n" + "".join(f"{k}={tools.rgb(v)}\n" for k, v in entries.items()))
    for part, colors in groups.items(): group(part, *colors)
    front, ink, rest, dim = bars
    out += [f"[General]\nName=Cove: {title}\nColorScheme={name}\n", "[KDE]\ncontrast=4\n",
            "[WM]\n" + "".join(f"{k}={tools.rgb(v)}\n" for k, v in dict(activeBackground=front, activeBlend=front, activeForeground=ink, inactiveBackground=rest, inactiveBlend=rest, inactiveForeground=dim).items()),
            # The same as Breeze: parts that can't be used are paler, other windows stay as they are
            "[ColorEffects:Disabled]\nColor=56,56,56\nColorAmount=0\nColorEffect=0\nContrastAmount=0.65\nContrastEffect=1\nIntensityAmount=0.1\nIntensityEffect=2\n",
            "[ColorEffects:Inactive]\nChangeSelectionColor=true\nColor=112,111,110\nColorAmount=0.025\nColorEffect=2\nContrastAmount=0.1\nContrastEffect=2\nEnable=false\nIntensityAmount=0\nIntensityEffect=0\n"]
    return "\n".join(out)

if __name__ == "__main__":
    if sys.argv[1:] != ["restore"]: sys.exit(__doc__)
    try: restore()
    except (OSError, ValueError, subprocess.CalledProcessError) as e: sys.exit(str(e))
