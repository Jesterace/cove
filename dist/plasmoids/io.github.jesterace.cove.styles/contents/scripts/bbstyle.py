#!/usr/bin/env python3
"""Turns Blackbox (and Fluxbox) style files into Plasma styles for Cove.

usage: bbstyle.py list                     the styles that were found, as JSON
       bbstyle.py apply FILE [OPACITY]     make a Plasma style (opacity 30 to 100) and switch to it
       bbstyle.py refresh                  make the current one again if Cove or the file changed
       bbstyle.py reset                    back to Cove's own glass
       bbstyle.py add FILE                 copy a style to the styles folder
       bbstyle.py titlebars on|off         whether window title bars follow the style
       bbstyle.py appcolors on|off         whether KDE apps get other colors while a style is on
       bbstyle.py appcolors style|blue     which ones: those of the style, or pale blue
       bbstyle.py wallpaper FILE W H       the background of the style as a picture, and use it
Only colors and textures are read. Commands in a style (rootCommand) are never run."""
import fnmatch, hashlib, json, os, re, shutil, struct, subprocess, sys, zlib
from pathlib import Path
sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))  # not there by itself with python3 -I or PYTHONSAFEPATH
import appcolors, titlebars

HOME = Path.home()
DATA = Path(os.environ.get("XDG_DATA_HOME") or HOME / ".local/share")
CONF = Path(os.environ.get("XDG_CONFIG_HOME") or HOME / ".config")
CACHE = Path(os.environ.get("XDG_CACHE_HOME") or HOME / ".cache")
THEMES = DATA / "plasma/desktoptheme"
OWN = DATA / "cove/styles"
BUNDLED = Path(__file__).resolve().parent.parent / "styles"
FOLDERS = [OWN, HOME / ".blackbox/styles", HOME / ".fluxbox/styles", BUNDLED, Path("/usr/share/blackbox/styles"), Path("/usr/share/fluxbox/styles")]
PREFIX = "cove-bb-"
VERSION = 3  # raise it when the pictures below change, so that "refresh" makes them again

# ---------------------------------------------------------------- colors
NAMES = """aliceblue f0f8ff antiquewhite faebd7 aqua 00ffff aquamarine 7fffd4 azure f0ffff beige f5f5dc bisque ffe4c4 black 000000 blanchedalmond ffebcd
blue 0000ff blueviolet 8a2be2 brown a52a2a burlywood deb887 cadetblue 5f9ea0 chartreuse 7fff00 chocolate d2691e coral ff7f50 cornflowerblue 6495ed
cornsilk fff8dc crimson dc143c cyan 00ffff darkblue 00008b darkcyan 008b8b darkgoldenrod b8860b darkgray a9a9a9 darkgreen 006400 darkkhaki bdb76b
darkmagenta 8b008b darkolivegreen 556b2f darkorange ff8c00 darkorchid 9932cc darkred 8b0000 darksalmon e9967a darkseagreen 8fbc8f darkslateblue 483d8b
darkslategray 2f4f4f darkturquoise 00ced1 darkviolet 9400d3 deeppink ff1493 deepskyblue 00bfff dimgray 696969 dodgerblue 1e90ff firebrick b22222
floralwhite fffaf0 forestgreen 228b22 fuchsia ff00ff gainsboro dcdcdc ghostwhite f8f8ff gold ffd700 goldenrod daa520 gray bebebe green 00ff00
greenyellow adff2f honeydew f0fff0 hotpink ff69b4 indianred cd5c5c indigo 4b0082 ivory fffff0 khaki f0e68c lavender e6e6fa lavenderblush fff0f5
lawngreen 7cfc00 lemonchiffon fffacd lightblue add8e6 lightcoral f08080 lightcyan e0ffff lightgoldenrod eedd82 lightgoldenrodyellow fafad2
lightgray d3d3d3 lightgreen 90ee90 lightpink ffb6c1 lightsalmon ffa07a lightseagreen 20b2aa lightskyblue 87cefa lightslateblue 8470ff
lightslategray 778899 lightsteelblue b0c4de lightyellow ffffe0 lime 00ff00 limegreen 32cd32 linen faf0e6 magenta ff00ff maroon b03060
mediumaquamarine 66cdaa mediumblue 0000cd mediumorchid ba55d3 mediumpurple 9370db mediumseagreen 3cb371 mediumslateblue 7b68ee
mediumspringgreen 00fa9a mediumturquoise 48d1cc mediumvioletred c71585 midnightblue 191970 mintcream f5fffa mistyrose ffe4e1 moccasin ffe4b5
navajowhite ffdead navy 000080 navyblue 000080 oldlace fdf5e6 olive 808000 olivedrab 6b8e23 orange ffa500 orangered ff4500 orchid da70d6
palegoldenrod eee8aa palegreen 98fb98 paleturquoise afeeee palevioletred db7093 papayawhip ffefd5 peachpuff ffdab9 peru cd853f pink ffc0cb
plum dda0dd powderblue b0e0e6 purple a020f0 red ff0000 rosybrown bc8f8f royalblue 4169e1 saddlebrown 8b4513 salmon fa8072 sandybrown f4a460
seagreen 2e8b57 seashell fff5ee sienna a0522d silver c0c0c0 skyblue 87ceeb slateblue 6a5acd slategray 708090 snow fffafa springgreen 00ff7f
steelblue 4682b4 tan d2b48c teal 008080 thistle d8bfd8 tomato ff6347 turquoise 40e0d0 violet ee82ee violetred d02090 wheat f5deb3 white ffffff
whitesmoke f5f5f5 yellow ffff00 yellowgreen 9acd32""".split()
NAMES = dict(zip(NAMES[::2], NAMES[1::2]))
SHADES = {"1": 1, "2": .932, "3": .804, "4": .548}  # X11's red1 to red4

def color(text):
    """X11 color text to (r, g, b), or None."""
    s = re.sub(r"\s", "", str(text or "")).lower().replace("grey", "gray")
    if m := re.fullmatch(r"#([0-9a-f]+)", s):
        n = len(m[1]) // 3
        if len(m[1]) not in (3, 6, 9, 12): return None
        return tuple(round(int(m[1][i * n:i * n + n], 16) * 255 / (16 ** n - 1)) for i in range(3))
    if m := re.fullmatch(r"rgb:([0-9a-f]{1,4})/([0-9a-f]{1,4})/([0-9a-f]{1,4})", s):
        return tuple(round(int(v, 16) * 255 / (16 ** len(v) - 1)) for v in m.groups())
    if m := re.fullmatch(r"gray(\d{1,3})", s): return (round(min(100, int(m[1])) * 2.55),) * 3
    if m := re.fullmatch(r"([a-z]+)([1-4])", s):
        base = NAMES.get(m[1])
        return tuple(round(int(base[i:i + 2], 16) * SHADES[m[2]]) for i in (0, 2, 4)) if base else None
    return tuple(int(NAMES[s][i:i + 2], 16) for i in (0, 2, 4)) if s in NAMES else None

hexa = lambda c: "#%02X%02X%02X" % tuple(c)
rgb = lambda c: ",".join(map(str, c))
mix = lambda a, b, t: tuple(round(x + (y - x) * t) for x, y in zip(a, b))
BLACK, WHITE = (0, 0, 0), (255, 255, 255)

def light(c):
    r, g, b = (v / 255 / 12.92 if v / 255 <= .04045 else ((v / 255 + .055) / 1.055) ** 2.4 for v in c)
    return .2126 * r + .7152 * g + .0722 * b

def contrast(a, b):
    a, b = sorted((light(a), light(b)))
    return (b + .05) / (a + .05)

def readable(back, *wanted):
    """The first wanted color that can be read on `back`, else black or white."""
    for c in wanted:
        if c and contrast(c, back) >= 3: return c
    return max((BLACK, WHITE), key=lambda c: contrast(c, back))

# ---------------------------------------------------------------- reading a style
class Style:
    def __init__(self, path):
        self.path = Path(path)
        raw = self.path.read_bytes()[:200_000]
        if b"\0" in raw: raise ValueError("not a style file")
        self.raw, self.keys = raw, []
        for line in raw.decode("utf-8", "replace").splitlines():
            m = re.match(r"\s*([A-Za-z*?][\w.*?-]*)\s*:\s*(.*?)\s*$", line)
            if m: self.keys.append((m[1].lower(), m[2]))
        if not any(k.startswith(("toolbar", "menu", "window", "*")) for k, _ in self.keys): raise ValueError("not a style file")

    def get(self, *names):
        """The value of the first of these keys that the style has. `*` in a style file stands for any part of a key."""
        for name in names:
            best, value = -1, None
            for key, text in self.keys:
                exact = key.replace("*", "").replace("?", "")
                if len(exact) >= best and fnmatch.fnmatchcase(name.lower(), key): best, value = len(exact), text
            if value: return value
        return None

    def color(self, *names):
        for name in names:
            if c := color(self.get(name)): return c
        return None

    def texture(self, name):
        """The texture of a part, or None when it shows what is behind it."""
        look = (self.get(name + ".appearance", name) or "").lower()
        if not look or "parentrelative" in look: return None
        kinds = ("crossdiagonal", "pipecross", "rectangle", "pyramid", "elliptic", "horizontal", "vertical", "diagonal")
        kind = next((k for k in kinds if k in look), "diagonal") if "gradient" in look else "solid"
        if "split" in look or "mirror" in look: kind = "vertical" if "vertical" in look else "pyramid"
        a, b = (name + ".color", name + ".color1"), (name + ".colorto", name + ".color2")
        if kind == "solid": one = self.color(name + ".backgroundcolor", *a) if self.get(name + ".appearance") else self.color(*a, name + ".backgroundcolor")
        else: one = self.color(*a, name + ".backgroundcolor")
        one = one or self.color(*b) or (128, 128, 128)
        two = one if kind == "solid" else self.color(*b) or one
        edge = None
        # In old styles borderColor is for the whole style, in new ones "border" asks for one.
        if "border" in look or not self.get(name + ".appearance"):
            wide = self.get(name + ".borderwidth", "borderwidth") or "1"
            if wide.strip() != "0": edge = self.color(name + ".bordercolor", "bordercolor") or BLACK
        return dict(kind=kind, a=one, b=two, bevel=1 if "raised" in look else -1 if "sunken" in look else 0,
                    inner="bevel2" in look, lines="interlaced" in look, edge=edge)

    @property
    def name(self):
        own, file = self.get("style.name"), self.path.name
        if own: return file if file.lower() == own.lower() else own
        return self.path.parent.name if self.path.name.lower() in ("theme.cfg", "style.cfg") else self.path.stem if self.path.suffix.lower() in (".style", ".txt") else self.path.name

    @property
    def author(self): return re.sub(r"\s*[(<]?\S+@\S+[)>]?", "", self.get("style.author") or "").strip()

def average(t):
    c = mix(t["a"], t["b"], .5)
    return mix(c, BLACK, .125) if t["lines"] else c

def plan(style):
    """What goes where: the textures and colors for Cove's parts."""
    bar = style.texture("toolbar") or style.texture("slit") or style.texture("menu.frame") or dict(kind="solid", a=(128,) * 3, b=(128,) * 3, bevel=0, inner=False, lines=False, edge=None)
    back = average(bar)
    ink = readable(back, style.color("toolbar.textcolor") if style.get("toolbar.textcolor") else None,
                   style.color("toolbar.button.piccolor", "toolbar.button.foregroundcolor"), style.color("toolbar.windowlabel.textcolor") if not style.texture("toolbar.windowlabel") else None)
    # Popups use the menu's texture, unless it needs another text color than the bar: Plasma has one color for both.
    popup = style.texture("menu.frame")
    if not popup or min(contrast(ink, popup["a"]), contrast(ink, popup["b"]), contrast(ink, average(popup))) < 2.5: popup = bar
    popup = dict(popup, edge=popup["edge"] or bar["edge"])

    clock = style.texture("toolbar.clock")
    pill_back = average(clock) if clock else back
    pill_ink = readable(pill_back, style.color("toolbar.clock.textcolor"), style.color("toolbar.label.textcolor"), ink)

    under = average(popup)
    vivid = lambda c: max(c) - min(c) > 40
    wanted = [style.color(*k) for k in (("menu.hilite.color", "menu.active.color1", "menu.active.backgroundcolor"), ("menu.active.textcolor", "menu.hilite.textcolor"),
              ("window.label.focus.color", "window.label.focus.color1"), ("window.title.focus.color", "window.title.focus.color1"), ("menu.title.color", "menu.title.color1", "menu.title.backgroundcolor"),
              ("menu.title.textcolor",), ("toolbar.label.color", "toolbar.label.color1"), ("toolbar.button.piccolor", "toolbar.button.foregroundcolor"))]
    accent = next((c for c in wanted if c and vivid(c) and contrast(c, under) >= 1.4), None) or next((c for c in wanted if c and contrast(c, under) >= 3), ink)
    pill_accent = accent if contrast(accent, pill_back) >= 2.5 else pill_ink
    chosen = style.texture("menu.active") or style.texture("menu.hilite")
    if not chosen or contrast(average(chosen), under) < 1.3: chosen = dict(kind="solid", a=accent, b=accent, bevel=0, inner=False, lines=False, edge=None)
    # The text runs over the whole gradient, so it has to stand out from both ends.
    worst = lambda c: min(contrast(c, chosen["a"]), contrast(c, chosen["b"]))
    wanted = style.color("menu.active.textcolor", "menu.hilite.textcolor")
    chosen_ink = wanted if wanted and worst(wanted) >= 3 else max((BLACK, WHITE), key=worst)
    # Drawn without the dark lines, but as dark as with them
    if chosen["lines"]: chosen = dict(chosen, a=mix(chosen["a"], BLACK, .125), b=mix(chosen["b"], BLACK, .125), lines=False)
    return dict(bar=bar, popup=popup, clock=clock, chosen=dict(chosen, edge=None), ink=ink, pillInk=pill_ink,
                accent=accent, pillAccent=pill_accent, chosenInk=chosen_ink, under=under, pillBack=pill_back)

# ---------------------------------------------------------------- drawing (Plasma's nine-piece frames as SVG)
def field(kind, x0, x1, y0, y1):
    """Where the gradient is between its two colors: a, b, c for a*x + b*y + c, with x and y from 0 to 1 over the piece."""
    a, b, c = {"vertical": (0, 1, 0), "horizontal": (1, 0, 0), "diagonal": (.5, .5, 0), "crossdiagonal": (-.5, .5, .5)}.get(kind, (0, 0, 0))
    return a * (x1 - x0), b * (y1 - y0), a * x0 + b * y0 + c

CENTERED = ("pyramid", "rectangle", "elliptic", "pipecross")  # their second color is in the middle; drawn from side to side

class Svg:
    def __init__(self):
        self.defs, self.out, self.y, self.n = [], [], 4, 0

    def hint(self, name, w=1, h=1):
        self.out.append(f'<rect id="{name}" x="0" y="{self.y}" width="{w}" height="{h}" fill="#f0f" fill-opacity="0"/>')
        self.y += h + 4

    def margins(self, prefix, size):
        for side in ("top", "bottom"): self.hint(f"{prefix}hint-{side}-margin", 1, size)
        for side in ("left", "right"): self.hint(f"{prefix}hint-{side}-margin", size, 1)

    def gradient(self, x, y, stops, spread=""):
        self.n += 1
        lines = "".join(f'<stop offset="{o:.5g}" stop-color="{hexa(c)}" stop-opacity="{a:.3g}"/>' for o, c, a in stops)
        self.defs.append(f'<linearGradient id="g{self.n}" gradientUnits="userSpaceOnUse" x1="{x[0]:.4f}" y1="{x[1]:.4f}" x2="{y[0]:.4f}" y2="{y[1]:.4f}"{spread}>{lines}</linearGradient>')
        return f'fill="url(#g{self.n})"'

    def paint(self, w, h, a, b, c, t, opacity):
        """Fill for a*x/w + b*y/h + c, from color t.a to t.b"""
        gx, gy = a / w, b / h
        n = gx * gx + gy * gy
        if n < 1e-12: return f'fill="{hexa(mix(t["a"], t["b"], min(1, max(0, c))))}" fill-opacity="{opacity:g}"'
        at = lambda v: (gx * (v - c) / n, gy * (v - c) / n)
        return self.gradient(at(0), at(1), ((0, t["a"], opacity), (1, t["b"], opacity)))

    def frame(self, prefix, t, r, opacity=1, size=(400, 40), flare=0, up=False, end=None, margin=None, mask=False, lines=True, pad=0):
        """Rounded frame with texture t. size: usual size, for the gradient. flare: width of the curve into the edge of the screen,
        up: with that edge at the bottom. lines: "ends" leaves them out of the part that is stretched. end: height of the corners on the side away from the edge."""
        W, H = size
        w, mid, end = r + flare, 20, end or r
        p = prefix + "-" if prefix else ""
        side = lambda n: min(.5, n / W)
        cols = {"left": (w, 0, side(r)), "": (mid, side(r), 1 - side(r)), "right": (w, 1 - side(r), 1)}
        # Next to the screen edge the corners are off, and the sides take their place. A floating island has them.
        if flare and up: rows = {"top": (end, 0, end / H), "": (H - end, end / H, 1), "bottom": (r, 1 - r / H, 1)}
        elif flare: rows = {"top": (r, 0, r / H), "": (H - end, 0, 1 - end / H), "bottom": (end, 1 - end / H, 1)}
        else: rows = {"top": (end, 0, end / H), "": (mid, end / H, 1 - end / H), "bottom": (end, 1 - end / H, 1)}
        if rows[""][1] > rows[""][2]: rows[""] = (mid, .5, .5)
        bevel, edge = t["bevel"], t["edge"]
        base = mix(t["a"], t["b"], .5)
        shine = max(.22, min(.9, sum((min(255, c * 1.5) - c) / max(1, 255 - c) for c in base) / 3))
        hi, lo = (WHITE, shine), (BLACK, .25)
        if bevel < 0: hi, lo = lo, (WHITE, min(shine, .55))

        for row, (h, y0, y1) in rows.items():
            for col, (cw, x0, x1) in cols.items():
                name = (row + col) or "center"
                fx, fy = col == "left", row == "top"   # drawn as a right and bottom piece, then flipped
                corner, wall = bool(row and col), bool(col and not row)
                def shape(k, j=None):
                    """The piece from inset k to the middle, or only the ring from inset k to j."""
                    if corner:
                        a = f"M{r-k} 0V{h-r}A{r-k} {r-k} 0 0 1 0 {h-k}"
                        return a + ("V0Z" if j is None else f"V{h-j}A{r-j} {r-j} 0 0 0 {r-j} {h-r}V0Z")
                    if wall and flare:
                        c = flare; s = lambda q: w - ((c + q) ** 2 - c * c) ** .5
                        a = f"M{s(k):.3f} 0A{c+k} {c+k} 0 0 0 {r-k} {c}V{h}"
                        return a + ("H0V0Z" if j is None else f"H{r-j}V{c}A{c+j} {c+j} 0 0 1 {s(j):.3f} 0Z")
                    if wall: return f"M{r-k} 0V{h}H{0 if j is None else r-j}V0Z"
                    if row: return f"M0 {h-k}H{cw}V{0 if j is None else h-j}H0Z"
                    return f"M0 0H{cw}V{h}H0Z" if j is None else ""
                turn = (flare and up) if wall else fy
                m = (-1 if fx else 1, -1 if turn else 1, cw if fx else 0, h if turn else 0)
                flip = f' transform="matrix({m[0]} 0 0 {m[1]} {m[2]} {m[3]})"' if m[0] < 0 or m[1] < 0 else ""
                def flipped(a, b, c):  # the gradient stays upright when its shape is flipped
                    if m[0] < 0: a, c = -a, c + a
                    if m[1] < 0: b, c = -b, c + b
                    return a, b, c
                if t["kind"] in CENTERED:
                    at = lambda x: mix(t["a"], t["b"], 1 - .75 * abs(2 * x - 1))
                    a, b = (cw, 0) if m[0] < 0 else (0, cw)
                    fill = self.gradient((a, 0), (b, 0), [(o, at(x0 + (x1 - x0) * o), opacity) for o in (0, .5, 1)])
                else: fill = self.paint(cw, h, *flipped(*field(t["kind"], x0, x1, y0, y1)), t, opacity)
                body = f'<path d="{shape(0)}"{flip} {fill}/>'
                if t["lines"] and lines and (row or lines != "ends"):
                    # Every second line is darker. The first line of a piece follows from its place in the frame.
                    first = round(y0 * H) % 2
                    ys = (h - first, h - first - 2) if turn else (first, first + 2)
                    body += f'<path d="{shape(0)}"{flip} {self.gradient((0, ys[0]), (0, ys[1]), ((0, BLACK, 0), (.5, BLACK, 0), (.5, BLACK, .25), (1, BLACK, .25)), " spreadMethod=" + chr(34) + "repeat" + chr(34))}/>'
                k = 0
                if edge and (corner or col or row):
                    body += f'<path d="{shape(0, 1)}"{flip} fill="{hexa(edge)}" fill-opacity="{max(opacity, .8):g}"/>'
                    k = 1
                if bevel and (corner or col or row):
                    k += t["inner"]
                    ring = shape(k, k + 1)
                    lit, dark = [c for c in (row, col) if c in ("top", "left")], [c for c in (row, col) if c in ("bottom", "right")]
                    if lit and dark:  # from light to dark around the corner
                        top = row == "top"
                        A, B = (0, h), (r, h - r)  # in the drawn shape: the end at the row, and the end at the column
                        first_, last = (hi, lo) if top else (lo, hi)
                        body += f'<path d="{ring}"{flip} {self.gradient(A, B, ((0, *first_), (.5, first_[0], 0), (.5, last[0], 0), (1, *last)))}/>'
                    else:
                        c, o = hi if lit else lo
                        body += f'<path d="{ring}"{flip} fill="{hexa(c)}" fill-opacity="{o:.3g}"/>'
                off = pad if row == "top" else 0
                high = h + (pad if row else 0)
                self.out.append(f'<g id="{p}{name}" transform="translate(20 {self.y})"><rect width="{cw}" height="{high}" fill="#000" fill-opacity="0"/>'
                                + (f'<g transform="translate(0 {off})">{body}</g>' if off else body) + "</g>")
                self.y += high + 4
        if mask:
            plain = dict(kind="solid", a=BLACK, b=BLACK, bevel=0, inner=False, lines=False, edge=None)
            self.frame("mask" + ("-" + prefix if prefix else ""), plain, r, 1, size, flare, up, end)
        if margin is not None: self.margins(p, margin)

    def save(self, path):
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(f'<svg xmlns="http://www.w3.org/2000/svg" width="100" height="{self.y}" viewBox="0 0 100 {self.y}"><defs>{"".join(self.defs)}</defs>'
                        '<rect id="hint-stretch-borders" width="1" height="1" fill="#f0f" fill-opacity="0"/>' + "\n".join(self.out) + "</svg>\n")

def flat(c): return dict(kind="solid", a=c, b=c, bevel=0, inner=False, lines=False, edge=None)

def draw(look, folder, opacity):
    ink = flat(look["ink"])
    for sub, o in (("", opacity), ("translucent/", opacity), ("solid/", 1), ("opaque/", 1)):
        s = Svg()
        s.frame("", look["bar"], 20, o, (240, 40), mask=True, margin=4)
        s.frame("north", look["bar"], 20, o, (200, 40), flare=16, mask=True, margin=4)
        s.frame("south", look["bar"], 20, o, (420, 60), flare=16, up=True, end=28, mask=True, margin=4)
        s.save(folder / f"{sub}widgets/panel-background.svg")
        s = Svg()  # no lines here: they would be stretched
        s.frame("", look["popup"], 24, max(o, .75), (600, 420), mask=True, margin=8, lines=False)
        s.save(folder / f"{sub}dialogs/background.svg")
        s = Svg()
        s.frame("", look["popup"], 12, max(o, .9), (200, 48), mask=True, margin=6, lines=False)
        s.save(folder / f"{sub}widgets/tooltip.svg")
    s = Svg()  # the labels in the islands and the dock. Cove looks for cove-styled to know that this style has its own colors.
    s.hint("cove-styled")
    if look["clock"]: s.frame("clock", dict(look["clock"], edge=None), 14, 1, (230, 28), margin=2)
    if look["clock"]: s.frame("dock", dict(look["clock"], edge=None), 15, 1, (420, 60), margin=2, lines="ends")
    if look["clock"] and look["clock"]["lines"]: s.hint("dock-lines")  # Cove draws the others, for any height of the dock
    s.save(folder / "widgets/cove-pill.svg")
    s = Svg()
    s.frame("normal", ink, 10, 0, margin=4)
    s.frame("hover", ink, 10, .10, margin=4)
    s.frame("selected", look["chosen"], 10, 1, (220, 34), margin=4, lines=False)
    s.frame("selected+hover", look["chosen"], 10, 1, (220, 34), margin=4, lines=False)
    s.save(folder / "widgets/viewitem.svg")
    s = Svg()
    for part in ("", "north-", "south-", "east-", "west-"): s.frame(part + "active-tab", ink, 10, .13, margin=4, pad=4 if part else 0)
    s.save(folder / "widgets/tabbar.svg")
    f = folder / "widgets/tasks.svg"  # Cove draws this in white
    if f.is_file(): f.write_text(f.read_text().replace('fill="#fff"', f'fill="{hexa(look["pillInk"])}"'))
    # Behind the dock icons: inside the label if there is one. The margins make the icons 22 smaller than the bar, or 12.
    s, high = Svg(), 11 if look["clock"] else 6
    for part, o in (("normal", 0), ("minimized", 0), ("hover", .12), ("focus", .14), ("attention", .14), ("progress", .25)):
        s.frame(part, flat(look["pillInk"]), 12, o, pad=high - 3 if look["clock"] else 5)
        for side in ("top", "bottom"): s.hint(f"{part}-hint-{side}-margin", 1, high)
        for side in ("left", "right"): s.hint(f"{part}-hint-{side}-margin", 6, 1)
    s.save(folder / "widgets/cove-tasks.svg")

def palette(look, name):
    under, ink, accent = look["under"], look["ink"], look["accent"]
    dark = light(ink) > light(under)
    deeper, lifted = mix(under, BLACK if dark else WHITE, .25 if dark else .45), mix(under, ink, .12)
    groups = {"Window": (under, lifted), "Header": (under, lifted), "Tooltip": (under, lifted), "Button": (lifted, mix(under, ink, .2)), "View": (deeper, mix(deeper, ink, .06)),
              "Complementary": (look["pillBack"], mix(look["pillBack"], look["pillInk"], .12)), "Selection": (accent, mix(accent, BLACK, .3))}
    out = ""
    for group, (back, other) in groups.items():
        fg, hot = ink, accent
        if group == "Complementary": fg, hot = look["pillInk"], look["pillAccent"]
        # In lists the selected row has the texture of the style, and this is the text on it.
        if group == "Selection": fg = hot = look["chosenInk"]
        link = fg if group == "Selection" else hot if contrast(hot, back) >= 3 else fg
        focus = accent if group == "Selection" else hot
        out += f"[Colors:{group}]\n" + "".join(f"{k}={rgb(v)}\n" for k, v in sorted({
            "BackgroundNormal": back, "BackgroundAlternate": other, "ForegroundNormal": fg, "ForegroundInactive": mix(fg, back, .3), "ForegroundActive": link,
            "ForegroundLink": link, "ForegroundVisited": link, "ForegroundPositive": link, "ForegroundNeutral": mix(fg, back, .15),
            "ForegroundNegative": max(((200, 30, 30), (255, 110, 110)), key=lambda c: contrast(c, back)), "DecorationFocus": focus, "DecorationHover": focus}.items())) + "\n"
    return out + f"[General]\nName={name}\nColorScheme=Cove\n"

# ---------------------------------------------------------------- Plasma
def current():
    group = ""
    try:
        for line in (CONF / "plasmarc").read_text().splitlines():
            if line.startswith("["): group = line.strip()
            elif group == "[Theme]" and line.startswith("name="): return line[5:].strip()
    except OSError: pass
    return ""

def switch(name):
    subprocess.run(["kwriteconfig6", "--file", "plasmarc", "--group", "Theme", "--key", "name", "--notify", name], check=True)

def clean(keep):
    """Removes the Plasma styles from earlier choices. Only folders that this script made."""
    for folder in THEMES.glob(PREFIX + "*"):
        if folder.name not in keep and (folder / "cove-source.json").is_file():
            shutil.rmtree(folder, ignore_errors=True)
            for old in CACHE.glob(f"plasma_theme_{folder.name}*"): old.unlink(missing_ok=True)

def build(path, opacity):
    style = Style(path)
    base = THEMES / "cove"
    if not (base / "metadata.json").is_file(): raise ValueError("Cove is not installed")
    # Another name for every other look: Plasma keeps pictures of a style that it has seen.
    mark = hashlib.sha256(b"\0".join((style.raw, str(opacity).encode(), str(VERSION).encode(), (base / "metadata.json").read_bytes()))).hexdigest()[:10]
    name = PREFIX + mark
    folder = THEMES / name
    if not (folder / "cove-source.json").is_file():
        tmp = THEMES / (name + ".new")
        shutil.rmtree(tmp, ignore_errors=True)
        shutil.copytree(base, tmp)
        look = plan(style)
        draw(look, tmp, opacity / 100)
        title = re.sub(r"[^\w .,'()&+-]", "", style.name)[:60] or "Blackbox"
        (tmp / "colors").write_text(palette(look, title))
        meta = json.loads((tmp / "metadata.json").read_text())
        meta["KPlugin"].update(Id=name, Name=f"Cove: {title}", Description="Made from a Blackbox style by Cove Styles")
        (tmp / "metadata.json").write_text(json.dumps(meta, indent=2) + "\n")
        (tmp / "cove-source.json").write_text(json.dumps({"path": str(Path(path).absolute()), "opacity": opacity}) + "\n")
        shutil.rmtree(folder, ignore_errors=True)
        tmp.rename(folder)
    return name

def frames(path, asked=True, only=None):
    """The window title bars and the colors in apps. The panels do not depend on them, so a problem here is only reported."""
    style, problems = Style(path), []
    for part, what in ((titlebars, "title bars"), (appcolors, "app colors")):
        if only not in (None, part): continue
        try: part.use(sys.modules[__name__], style, hashlib.sha256(style.raw).hexdigest()[:10], asked)
        except (OSError, ValueError, TypeError, subprocess.CalledProcessError) as e: problems.append(f"The {what} could not be changed: {e}")
    if problems: raise ValueError(" ".join(problems))

def apply(path, opacity=100, asked=True):
    before, name = current(), build(path, max(30, min(100, int(opacity))))
    if name != before: switch(name)
    clean({name, before})  # Plasma can still be reading the previous one
    frames(path, asked)

def reset():
    switch("cove")
    clean({current()})
    titlebars.restore()
    appcolors.restore()

def follow(part, choice):
    if part is appcolors and choice in ("style", "blue"): part.remember(look=choice)
    elif choice in ("on", "off"): part.remember(on=choice == "on")
    else: raise ValueError("on or off")
    now = source()
    if choice == "off": part.restore()
    elif now: frames(now["path"], only=part)

def source():
    try: return json.loads((THEMES / current() / "cove-source.json").read_text()) if current().startswith(PREFIX) else None
    except (OSError, ValueError): return None

def refresh():
    now = source()
    if now and Path(now["path"]).is_file(): apply(now["path"], now["opacity"], False)

def listing():
    found, seen = [], set()
    for folder in FOLDERS:
        if not folder.is_dir(): continue
        for f in sorted(folder.iterdir(), key=lambda f: f.name.lower()):
            if f.is_dir(): f = next((f / n for n in ("theme.cfg", "style.cfg") if (f / n).is_file()), f)
            if not f.is_file(): continue
            try:
                s = Style(f)
                key = hashlib.sha256(s.raw).digest()
                if key in seen: continue
                look = plan(s)
            except (OSError, ValueError): continue
            seen.add(key)
            tex = lambda t: t and dict(kind=t["kind"], a=hexa(t["a"]), b=hexa(t["b"]), bevel=t["bevel"], lines=t["lines"], edge=t["edge"] and hexa(t["edge"]))
            found.append(dict(name=s.name, author=s.author, path=str(f), bar=tex(look["bar"]), clock=tex(look["clock"]), ink=hexa(look["ink"]),
                              pillInk=hexa(look["pillInk"]), pillAccent=hexa(look["pillAccent"]), accent=hexa(look["accent"]), wallpaper=background(s) is not None, own=folder == OWN))
    now = source()
    print(json.dumps(dict(styles=found, current=now and now["path"], opacity=now["opacity"] if now else 100, titlebars=titlebars.state()["on"], engine=titlebars.engine() is not None,
                          appcolors=appcolors.state()["on"] and appcolors.ready(), look=appcolors.state()["look"])))

def add(path):
    s, source_ = Style(path), Path(path)
    OWN.mkdir(parents=True, exist_ok=True)
    name = source_.parent.name if source_.name.lower() in ("theme.cfg", "style.cfg") else source_.name
    target, n = OWN / name, 2
    while target.exists() and target.read_bytes() != source_.read_bytes(): target, n = OWN / f"{name} {n}", n + 1
    if not target.exists(): target.write_bytes(source_.read_bytes())
    print(target)

# ---------------------------------------------------------------- wallpaper
def background(style):
    """The background that a style asks bsetroot for: (kind, from, to, lines), or None. The command itself is not run."""
    words = (style.get("rootcommand") or "").split()
    if not words or Path(words[0]).name not in ("bsetroot", "fbsetroot", "fbsetbg"): return None
    after = lambda flag: next((words[i + 1] for i, w in enumerate(words[:-1]) if w == flag), None)
    if c := color(after("-solid")): return "solid", c, c, False
    a, b, kind = color(after("-from")), color(after("-to")), (after("-gradient") or "").lower()
    if not a or not b or not kind: return None
    kinds = ("crossdiagonal", "pipecross", "rectangle", "pyramid", "elliptic", "horizontal", "vertical", "diagonal")
    return next((k for k in kinds if k in kind), "diagonal"), a, b, "interlaced" in kind

def picture(back, w, h):
    kind, a, b, lines = back
    def ramp(ts, dark): return bytes(int(max(0, min(255, (x + (y - x) * t) * (.75 if dark else 1))) + .5) for t in ts for x, y in zip(a, b))
    xs = [x / (w - 1) for x in range(w)]
    rows, kept = [], {}
    for y in range(h):
        v, dark = y / (h - 1), lines and y % 2 == 1
        if kind in ("solid", "horizontal"):
            if dark not in kept: kept[dark] = ramp(xs if kind == "horizontal" else [0] * w, dark)
            row = kept[dark]
        elif kind == "vertical": row = ramp([v], dark) * w
        elif kind in ("diagonal", "crossdiagonal"):
            row = ramp([(x + v) / 2 for x in xs] if kind == "diagonal" else [(1 - x + v) / 2 for x in xs], dark)
        else: row = ramp([1 - abs(x - .5) - abs(v - .5) for x in xs], dark)
        rows.append(b"\0" + row)
    chunk = lambda name, data: struct.pack(">I", len(data)) + name + data + struct.pack(">I", zlib.crc32(name + data))
    return b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(b"".join(rows), 6)) + chunk(b"IEND", b"")

def wallpaper(path, w, h):
    back = background(Style(path))
    if not back: raise ValueError("this style has no background that can be drawn")
    data = picture(back, max(640, min(7680, int(w))), max(480, min(4320, int(h))))
    folder = DATA / "cove/wallpapers"
    folder.mkdir(parents=True, exist_ok=True)
    f = folder / (hashlib.sha256(data).hexdigest()[:12] + ".png")
    f.write_bytes(data)
    subprocess.run(["plasma-apply-wallpaperimage", str(f)], check=True, stdout=subprocess.DEVNULL)

if __name__ == "__main__":
    what, args = (sys.argv[1] if len(sys.argv) > 1 else ""), sys.argv[2:]
    jobs = dict(list=(listing, 0, 0), apply=(apply, 1, 2), refresh=(refresh, 0, 0), reset=(reset, 0, 0), titlebars=(lambda choice: follow(titlebars, choice), 1, 1),
                appcolors=(lambda choice: follow(appcolors, choice), 1, 1), add=(add, 1, 1), wallpaper=(wallpaper, 3, 3))
    if what not in jobs or not jobs[what][1] <= len(args) <= jobs[what][2]: sys.exit(__doc__)
    try: jobs[what][0](*args)
    except (OSError, ValueError, subprocess.CalledProcessError) as e: sys.exit(str(e))
