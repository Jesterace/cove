#!/usr/bin/env python3
"""Window title bars in the look of a Blackbox style, as a theme for Aurorae (KWin's engine for drawn title bars).

usage: titlebars.py restore    puts back the title bars from before the first style
bbstyle.py does the rest."""
import json, os, re, shutil, subprocess, sys
from pathlib import Path

HOME = Path.home()
CONF = Path(os.environ.get("XDG_CONFIG_HOME") or HOME / ".config")
THEMES = Path(os.environ.get("XDG_DATA_HOME") or HOME / ".local/share") / "aurorae/themes"
STATE = Path(os.environ.get("XDG_STATE_HOME") or HOME / ".local/state") / "cove/titlebars.json"
GROUP = "org.kde.kdecoration2"
KEYS = ("library", "theme", "BorderSize", "BorderSizeAuto")
PREFIX, MARK = "cove-bb-", "__aurorae__svg__"
VERSION = 3  # raise it when the pictures below change

# ---------------------------------------------------------------- settings
def engine():
    """The Aurorae plugin that this Plasma has, or None."""
    roots = [Path(p) for p in os.environ.get("QT_PLUGIN_PATH", "").split(":") if p]
    roots += [Path("/usr") / p for p in ("lib/qt6/plugins", "lib64/qt6/plugins", "lib/qt/plugins", "lib64/qt/plugins")] + list(Path("/usr/lib").glob("*-linux-gnu*/qt6/plugins"))
    for name in ("org.kde.kwin.aurorae.v2", "org.kde.kwin.aurorae"):
        if any((r / "org.kde.kdecoration3" / (name + ".so")).is_file() for r in roots): return name
    return None

def setting():
    """What kwinrc says about title bars now. A key that is not there is None."""
    found, group = dict.fromkeys(KEYS), ""
    try:
        for line in (CONF / "kwinrc").read_text().splitlines():
            if line.startswith("["): group = line.strip()
            elif group == f"[{GROUP}]" and "=" in line:
                key, value = line.split("=", 1)
                if key.strip() in found: found[key.strip()] = value.strip()
    except OSError: pass
    return found

def write(values):
    for key, value in values.items():
        subprocess.run(["kwriteconfig6", "--file", "kwinrc", "--group", GROUP, "--key", key, *(["--delete"] if value is None else [value])], check=True)
    # Ask KWin to read it, like System Settings does
    subprocess.run(["dbus-send", "--session", "--type=signal", "/KWin", "org.kde.KWin.reloadConfig"], check=False, stderr=subprocess.DEVNULL)

def state():
    try: return dict({"on": True, "before": None}, **json.loads(STATE.read_text()))
    except (OSError, ValueError): return {"on": True, "before": None}

def remember(**changes):
    STATE.parent.mkdir(parents=True, exist_ok=True)
    new = STATE.with_suffix(".new")
    new.write_text(json.dumps(dict(state(), **changes)) + "\n")
    new.replace(STATE)

def ours(): return (setting()["theme"] or "").startswith(MARK + PREFIX)

def clean(keep=()):
    for folder in THEMES.glob(PREFIX + "*"):
        if folder.name not in keep and (folder / "cove").is_file(): shutil.rmtree(folder, ignore_errors=True)

def restore():
    """Back to the title bars from before, unless someone chose other ones in the meantime."""
    if ours(): write(state()["before"] or dict.fromkeys(KEYS))
    if state()["before"]: remember(before=None)
    clean()

def use(tools, style, mark, asked=True):
    """asked: a style was chosen just now. If not, title bars that were picked in System Settings since then stay."""
    now, library = setting(), engine()
    if not state()["on"] or not library or (not asked and state()["before"] and not ours()): return
    name = f"{PREFIX}{mark}-{VERSION}"
    folder = THEMES / name
    if not (folder / "cove").is_file():
        tmp = THEMES / (name + ".new")
        shutil.rmtree(tmp, ignore_errors=True)
        tmp.mkdir(parents=True)
        draw(tools, style, tmp, name)
        (tmp / "cove").touch()
        shutil.rmtree(folder, ignore_errors=True)
        tmp.rename(folder)
    old = (now["theme"] or "").removeprefix(MARK)
    if not ours(): remember(before=now)
    if old != name:
        # Room for the strip at the bottom, see EDGE. Without a strip, a width that was picked in System Settings stays.
        own = state()["before"]
        if handle_height(style): sides = dict(BorderSize="VeryLarge", BorderSizeAuto="false")
        elif own["BorderSizeAuto"] == "false": sides = dict(BorderSize=own["BorderSize"], BorderSizeAuto="false")
        else: sides = dict(BorderSize="None", BorderSizeAuto="false")
        write(dict(library=library, theme=MARK + name, **sides))
    clean({name, old})  # KWin can still be drawing with the previous one

# ---------------------------------------------------------------- drawing
T, R, INSET, CAP = 30, 15, 4, 11  # height of the title bar, its corners, room around the label, corners of the label
GRIP, SIDE = 34, 36               # width of the ends of the bottom strip, and of the corner pieces
# KWin only gives the bottom enough room if the sides are wide too: with "VeryLarge", 8 at the sides and 8 to 12 at the bottom.
# So the sides are see-through except for the outline: a window looks as if it had none, and they are the place to grab it for resizing.
EDGE = 8
PAD, WIDE = 24, 1000              # room for the shadow, and the usual width of a window, for the gradients

def screen_width():
    """Width of the widest screen, for the title bar of a maximized window. KWin repeats that picture sideways."""
    widths = []
    try:
        for part in json.loads((CONF / "kwinoutputconfig.json").read_text()):
            if part.get("name") == "outputs": widths = [o["mode"]["width"] / (o.get("scale") or 1) for o in part["data"] if "mode" in o]
    except (OSError, ValueError, KeyError, TypeError, AttributeError): pass
    return round(min(7680, max(640, max(widths, default=1920))))

def handle_height(style):
    """Height of the strip under a window: larger than the style says, as those are from the time of coarse screens. 0: the style has none."""
    size = re.match(r"\d+", style.get("window.handleheight", "window.handlewidth", "handlewidth") or "5")
    size = int(size[0]) if size else 5
    return size and max(6, min(10, round(size * 1.6)))

def looks(tools, style):
    """The textures and text colors of an active and an inactive window. An inactive one gets no color and no label."""
    gray = lambda c: (round(.299 * c[0] + .587 * c[1] + .114 * c[2]),) * 3
    panel = tools.plan(style)
    bar = style.texture("window.title.focus") or panel["bar"]
    label = style.texture("window.label.focus")
    ink = tools.readable(tools.average(label or bar), style.color("window.label.focus.textcolor"), style.color("window.button.focus.piccolor", "window.button.focus.foregroundcolor"))
    rest = style.texture("window.title.unfocus") or bar
    rest = dict(rest, a=gray(rest["a"]), b=gray(rest["b"]), edge=rest["edge"] and gray(rest["edge"]))
    back = tools.average(rest)
    strong = max((tools.BLACK, tools.WHITE), key=lambda c: tools.contrast(c, back))
    dim = next((c for c in (tools.mix(strong, back, t / 20) for t in range(8, -1, -1)) if tools.contrast(c, back) >= 4.5), strong)
    frame = lambda t: style.color("window.frame.focuscolor", "window.frame.focus.bordercolor", "window.frame.bordercolor", "bordercolor") or t["edge"] or tools.mix(tools.average(t), tools.BLACK, .5)
    def foot(state, bar, label):
        """The strip under the window and its two ends"""
        strip = style.texture(f"window.handle.{state}") or bar
        return dict(strip=strip, grip=style.texture(f"window.grip.{state}") or (strip if style.get(f"window.grip.{state}.appearance", f"window.grip.{state}") else label or strip))
    plain = {k: dict(t, a=gray(t["a"]), b=gray(t["b"])) for k, t in foot("unfocus", rest, None).items()}
    high = handle_height(style)
    return (dict(bar=bar, label=label, ink=ink, edge=frame(bar), shadow=.42, high=high, **foot("focus", bar, label)),
            dict(bar=rest, label=None, ink=dim, edge=gray(frame(rest)), shadow=.22, high=high, **plain))

class Sheet:
    """One svg with the pieces of the window frame."""
    def __init__(self, tools):
        self.t, self.s, self.body = tools, tools.Svg(), []

    def add(self, d, fill): self.body.append(f'<path d="{d}" {fill}/>')
    def flat(self, d, c, o): self.add(d, f'fill="{self.t.hexa(c)}" fill-opacity="{o:.3g}"')

    def texture(self, d, x, y, w, h, t, x0, x1):
        """Path d with texture t; x, y, w, h: the box that the gradient covers, x0 to x1: which part of the title bar that is."""
        if t["kind"] in self.t.CENTERED:
            at = lambda v: self.t.mix(t["a"], t["b"], 1 - .75 * abs(2 * v - 1))
            fill = self.s.gradient((x, 0), (x + w, 0), [(o, at(x0 + (x1 - x0) * o), 1) for o in (0, .5, 1)])
        else:
            a, b, c = self.t.field(t["kind"], x0, x1, 0, 1)
            fill = self.t.Svg.paint(self.s, w, h, a, b, c - a * x / w - b * y / h, t, 1)
        self.add(d, fill)
        if t["lines"]: self.add(d, self.s.gradient((0, y), (0, y + 2), ((0, self.t.BLACK, 0), (.5, self.t.BLACK, 0), (.5, self.t.BLACK, .25), (1, self.t.BLACK, .25)), ' spreadMethod="repeat"'))

    def shine(self, t):
        """How strong the light edge of a raised part is: weaker on dark ones."""
        return max(.14, min(.7, sum((min(255, c * 1.5) - c) / max(1, 255 - c) for c in self.t.average(t)) / 3))

    def glow(self, d, a, b, strength, round_=None):
        """The shadow, from a (at the window) to b. round_: center and radius, around a corner."""
        stops = "".join(f'<stop offset="{o:.4g}" stop-color="#000" stop-opacity="{strength * (1 - k) ** 2:.4g}"/>' for k in (0, .15, .3, .5, .7, .85, 1)
                        for o in [k if not round_ else (R + k * PAD) / (R + PAD)])
        self.s.n += 1
        if round_: self.s.defs.append(f'<radialGradient id="g{self.s.n}" gradientUnits="userSpaceOnUse" cx="{a[0]}" cy="{a[1]}" r="{R + PAD}">{stops}</radialGradient>')
        else: self.s.defs.append(f'<linearGradient id="g{self.s.n}" gradientUnits="userSpaceOnUse" x1="{a[0]}" y1="{a[1]}" x2="{b[0]}" y2="{b[1]}">{stops}</linearGradient>')
        self.add(d, f'fill="url(#g{self.s.n})"')

    def piece(self, name, w, h):
        self.s.out.append(f'<g id="{name}" transform="translate(20 {self.s.y})"><rect width="{w}" height="{h}" fill="#000" fill-opacity="0"/>{"".join(self.body)}</g>')
        self.s.y += h + 4
        self.body = []

    def bevelled(self, x, y, w, h, t, x0, x1, ends=False):
        """A box with texture t and its light and dark edges"""
        self.texture(f"M{x} {y}H{x + w}V{y + h}H{x}Z", x, y, w, h, t, x0, x1)
        if not t["bevel"] or h < 3: return
        light, dark = (self.t.WHITE, self.shine(t)), (self.t.BLACK, .25)
        up, down = (light, dark) if t["bevel"] > 0 else (dark, light)
        self.flat(f"M{x} {y}H{x + w}V{y + 1}H{x}Z", *up)
        self.flat(f"M{x} {y + h - 1}H{x + w}V{y + h}H{x}Z", *down)
        if ends:
            self.flat(f"M{x} {y + 1}H{x + 1}V{y + h - 1}H{x}Z", *up)
            self.flat(f"M{x + w - 1} {y + 1}H{x + w}V{y + h - 1}H{x + w - 1}Z", *down)

    def window(self, prefix, look):
        bar, label, edge, dark = look["bar"], look["label"], look["edge"], look["shadow"]
        wide, full = PAD + R, PAD + SIDE                               # up to the end of the round corner, and of the piece
        shine = self.shine(bar)
        high = look["high"]
        foot = R - high - 1                                             # the line above the strip. All of it has to be inside the window: KWin stretches what is outside, the shadow
        end = bar["b"] if bar["kind"] == "vertical" else self.t.average(bar)
        for right in (False, True):
            side = "right" if right else "left"
            X = (lambda x: full - x) if right else (lambda x: x)       # mirrored for the right side
            turn = 0 if right else 1                                    # direction of an arc from the side to the top
            x0, x1 = (1 - R / WIDE, 1) if right else (0, R / WIDE)
            box = X(wide) if right else PAD
            straight = (0 if right else wide, SIDE - R)                 # the rest of the piece
            part = (1 - SIDE / WIDE, 1 - R / WIDE) if right else (R / WIDE, SIDE / WIDE)
            # Top corner
            self.glow(f"M{X(0)} 0H{X(wide)}V{wide}H{X(0)}Z", (X(wide), wide), None, dark, True)
            self.glow(f"M{X(0)} {wide}H{X(PAD)}V{PAD + T}H{X(0)}Z", (X(PAD), 0), (X(0), 0), dark)
            self.flat(f"M{X(PAD - 1)} {PAD + T}V{wide}A{R + 1} {R + 1} 0 0 {turn} {X(wide)} {PAD - 1}V{PAD}A{R} {R} 0 0 {1 - turn} {X(PAD)} {wide}V{PAD + T}Z", edge, .85)
            self.texture(f"M{X(PAD)} {PAD + T}V{wide}A{R} {R} 0 0 {turn} {X(wide)} {PAD}V{PAD + T}Z", box, PAD, R, T, bar, x0, x1)
            if bar["bevel"] > 0:
                self.flat(f"M{X(PAD)} {PAD + T}V{wide}A{R} {R} 0 0 {turn} {X(wide)} {PAD}V{PAD + 1}A{R - 1} {R - 1} 0 0 {1 - turn} {X(PAD + 1)} {wide}V{PAD + T}Z", self.t.WHITE, shine)
                self.flat(f"M{X(PAD)} {PAD + T - 1}H{X(wide)}V{PAD + T}H{X(PAD)}Z", self.t.BLACK, .25)
            if label:
                y = PAD + INSET
                self.texture(f"M{X(wide)} {y}A{CAP} {CAP} 0 0 {1 - turn} {X(wide)} {y + 2 * CAP}Z", X(wide) if right else wide - CAP, y, CAP, 2 * CAP, label, *((1 - CAP / WIDE, 1) if right else (0, CAP / WIDE)))
                if label["bevel"]:
                    up, down = ((self.t.BLACK, .25), (self.t.WHITE, .4)) if label["bevel"] < 0 else ((self.t.WHITE, .4), (self.t.BLACK, .25))
                    m = y + CAP
                    self.flat(f"M{X(wide - CAP)} {m}A{CAP} {CAP} 0 0 {turn} {X(wide)} {y}V{y + 1}A{CAP - 1} {CAP - 1} 0 0 {1 - turn} {X(wide - CAP + 1)} {m}Z", *up)
                    self.flat(f"M{X(wide - CAP)} {m}A{CAP} {CAP} 0 0 {1 - turn} {X(wide)} {y + 2 * CAP}V{y + 2 * CAP - 1}A{CAP - 1} {CAP - 1} 0 0 {turn} {X(wide - CAP + 1)} {m}Z", *down)
            self.glow(f"M{straight[0]} 0h{straight[1]}V{PAD}h-{straight[1]}Z", (0, PAD), (0, 0), dark)
            self.flat(f"M{straight[0]} {PAD - 1}h{straight[1]}v1h-{straight[1]}Z", edge, .85)
            self.band(straight[1], PAD, look, *part, straight[0])
            self.piece(f"{prefix}-top{side}", full, PAD + T)
            # Side. The part inside the window only shows with window borders.
            self.glow(f"M{X(0)} 0H{X(PAD)}V20H{X(0)}Z", (X(PAD), 0), (X(0), 0), dark)
            self.flat(f"M{X(PAD - 1)} 0H{X(PAD)}V20H{X(PAD - 1)}Z", edge, .85)
            self.flat(f"M{X(PAD)} 0H{X(full)}V20H{X(PAD)}Z", end, 1)
            self.piece(f"{prefix}-{side}", full, 20)
            # Bottom corner
            self.glow(f"M{X(0)} 0H{X(wide)}V{wide}H{X(0)}Z", (X(wide), 0), None, dark, True)
            self.glow(f"M{straight[0]} {R}h{straight[1]}V{wide}h-{straight[1]}Z", (0, R), (0, wide), dark)
            self.flat(f"M{X(PAD - 1)} 0H{X(full)}V{R + 1}H{X(PAD - 1)}Z", edge, .85)
            self.flat(f"M{X(PAD)} 0H{X(full)}V{R}H{X(PAD)}Z", end, 1)
            if high:
                self.flat(f"M{X(PAD)} {foot}H{X(full)}V{R}H{X(PAD)}Z", edge, 1)
                self.bevelled(SIDE - GRIP if right else PAD, foot + 1, GRIP, high, look["grip"], 0, 1, True)
                left = SIDE - GRIP - 1
                self.bevelled(0 if right else full - left, foot + 1, left, high, look["strip"], *((1 - SIDE / WIDE, 1 - (GRIP + 1) / WIDE) if right else ((GRIP + 1) / WIDE, SIDE / WIDE)))
            self.piece(f"{prefix}-bottom{side}", full, wide)
        self.glow(f"M0 0H20V{PAD}H0Z", (0, PAD), (0, 0), dark)
        self.flat(f"M0 {PAD - 1}H20V{PAD}H0Z", edge, .85)
        self.band(20, PAD, look, SIDE / WIDE, 1 - SIDE / WIDE)
        self.piece(f"{prefix}-top", 20, PAD + T)
        self.glow(f"M0 {R}H20V{wide}H0Z", (0, R), (0, wide), dark)
        self.flat(f"M0 {R}H20V{R + 1}H0Z", edge, .85)
        self.flat(f"M0 0H20V{R}H0Z", end, 1)
        if high:
            self.flat(f"M0 {foot}H20V{foot + 1}H0Z", edge, 1)
            self.bevelled(0, foot + 1, 20, high, look["strip"], SIDE / WIDE, 1 - SIDE / WIDE)
        self.piece(f"{prefix}-bottom", 20, wide)
        self.flat("M0 0H20V20H0Z", end, 1)
        self.piece(f"{prefix}-center", 20, 20)

    def band(self, w, y, look, x0, x1, x=0):
        """The straight part of the title bar"""
        bar, label = look["bar"], look["label"]
        line = lambda at, c, o: self.flat(f"M{x} {at}h{w}v1h-{w}Z", c, o)
        self.texture(f"M{x} {y}h{w}v{T}h-{w}Z", x, y, w, T, bar, x0, x1)
        if bar["bevel"] > 0: line(y, self.t.WHITE, self.shine(bar)); line(y + T - 1, self.t.BLACK, .25)
        if label:
            top, high = y + INSET, 2 * CAP
            self.texture(f"M{x} {top}h{w}v{high}h-{w}Z", x, top, w, high, label, x0, x1)
            if label["bevel"]:
                up, down = ((self.t.BLACK, .25), (self.t.WHITE, .4)) if label["bevel"] < 0 else ((self.t.WHITE, .4), (self.t.BLACK, .25))
                line(top, *up); line(top + high - 1, *down)

    def maximized(self, prefix, look, width):
        """KWin only draws the center for a maximized window. Tiled, its first row is the title bar; the window covers the rest."""
        self.band(width, 0, look, 0, 1)
        self.piece(f"{prefix}-center", width, T)
        self.s.hint(f"{prefix}-hint-tile-center")

ICONS = {  # in a box of 18
    "close": "M5.5 5.5L12.5 12.5M12.5 5.5L5.5 12.5", "minimize": "M5 9H13", "maximize": "M5.5 5.5H12.5V12.5H5.5Z", "restore": "M5 7.5H10.5V13H5ZM7.5 7.5V5H13V10.5H10.5",
    "alldesktops": "M9 6.8A2.2 2.2 0 1 1 8.99 6.8Z", "keepabove": "M5.5 10.5L9 7L12.5 10.5", "keepbelow": "M5.5 7.5L9 11L12.5 7.5", "shade": "M5 5.5H13M6 11.5L9 8.5L12 11.5",
    "help": "M6.8 7A2.2 2.2 0 1 1 9 9.3V10.3M9 12.6V12.9", "appmenu": "M5 6H13M5 9H13M5 12H13"}

def button(tools, path, active, inactive):
    parts, y = [], 0
    for name, look, strength, back in (("active", active, 1, 0), ("hover", active, 1, .22), ("pressed", active, 1, .38), ("deactivated", active, .4, 0),
                                       ("inactive", inactive, 1, 0), ("hover-inactive", inactive, 1, .18), ("pressed-inactive", inactive, 1, .3), ("deactivated-inactive", inactive, .4, 0)):
        c = tools.hexa(look["ink"])
        disc = f'<circle cx="9" cy="9" r="9" fill="{c}" fill-opacity="{back}"/>' if back else ""
        parts.append(f'<g id="{name}-center" transform="translate(0 {y})"><rect width="18" height="18" fill="#000" fill-opacity="0"/>{disc}'
                     f'<path d="{path}" fill="none" stroke="{c}" stroke-opacity="{strength}" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round"/></g>')
        y += 22
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="18" height="{y}" viewBox="0 0 18 {y}">{"".join(parts)}</svg>\n'

def draw(tools, style, folder, name):
    active, inactive = looks(tools, style)
    sheet, width = Sheet(tools), screen_width()
    for prefix, look in (("", active), ("-inactive", inactive)):
        sheet.window("decoration" + prefix, look)
        sheet.maximized("decoration-maximized" + prefix, look, width)
    s = sheet.s
    (folder / "decoration.svg").write_text(f'<svg xmlns="http://www.w3.org/2000/svg" width="{width + 40}" height="{s.y}" viewBox="0 0 {width + 40} {s.y}"><defs>{"".join(s.defs)}</defs>'
                                           '<rect id="hint-stretch-borders" width="1" height="1" fill="#f0f" fill-opacity="0"/>' + "\n".join(s.out) + "</svg>\n")
    for icon, path in ICONS.items(): (folder / f"{icon}.svg").write_text(button(tools, path, active, inactive))
    place = (style.get("window.justify", "window.alignment") or "center").strip().capitalize()
    title = re.sub(r"[^\w .,'()&+-]", "", style.name)[:60] or "Blackbox"
    rgb = lambda c: ",".join(map(str, c))
    high = active["high"]
    edge = EDGE if high else 0  # the outline is inside the window, except where KWin leaves no room for it
    (folder / f"{name}rc").write_text(f"""[General]
ActiveTextColor={rgb(active["ink"])}
InactiveTextColor={rgb(inactive["ink"])}
TitleAlignment={place if place in ("Left", "Right") else "Center"}
TitleVerticalAlignment=Center
Animation=0
Shadow=true

[Layout]
BorderLeft={EDGE if high else 1}
BorderRight={EDGE if high else 1}
BorderBottom={high + 2 if high else 1}
TitleEdgeTop=4
TitleEdgeBottom=3
TitleEdgeLeft={9 + edge}
TitleEdgeRight={9 + edge}
TitleEdgeTopMaximized=3
TitleEdgeBottomMaximized=3
TitleEdgeLeftMaximized=9
TitleEdgeRightMaximized=9
TitleBorderLeft=8
TitleBorderRight=8
TitleHeight={T - 6}
ButtonWidth=18
ButtonHeight=18
ButtonSpacing=6
ButtonMarginTop=3
ButtonMarginTopMaximized=3
ExplicitButtonSpacer=8
PaddingLeft={PAD - edge}
PaddingRight={PAD - edge}
PaddingTop={PAD - 1}
PaddingBottom={PAD - 1 if high else PAD}
""")
    (folder / "metadata.desktop").write_text(f"[Desktop Entry]\nName=Cove: {title}\nComment=Made from a Blackbox style by Cove Styles\n")

if __name__ == "__main__":
    if sys.argv[1:] != ["restore"]: sys.exit(__doc__)
    try: restore()
    except (OSError, subprocess.CalledProcessError) as e: sys.exit(str(e))
