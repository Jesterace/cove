#!/usr/bin/env python3
"""Builds the Cove widgets and Plasma style into dist/.
usage: tools/build.py <folder with node_modules: lucide-static, @fontsource-variable/outfit>"""
import json, re, shutil, sys
from pathlib import Path

root = Path(__file__).resolve().parent.parent
npm = Path(sys.argv[1]) / "node_modules"
dist = root / "dist"
shutil.rmtree(dist, ignore_errors=True)

ID = "io.github.jesterace.cove."
ACCENT = "#3D8BFD"
TINT = "#10131A"        # glass colour
GLASS, SOLID = 0.70, 1  # opacity with blur, and for Plasma's "opaque" setting

# ---------------------------------------------------------------- style (SVG)
def paint(color):
    """The accent follows the style's color file, which the accent color setting changes."""
    return 'class="ColorScheme-Highlight" fill="currentColor"' if color == ACCENT else f'fill="{color}"'

class Svg:
    """Collects the nine pieces of one or more Plasma frames, laid out apart from each other."""
    def __init__(self):
        self.out, self.y = [], 0

    def hint(self, name, w=1, h=1):
        self.out.append(f'<rect id="{name}" x="0" y="{self.y}" width="{w}" height="{h}" fill="#f0f" fill-opacity="0"/>')
        self.y += h + 4

    def piece(self, name, w, h, body):
        """body: markup drawn in a w by h box; the clear rect keeps the piece's size exact."""
        self.out.append(f'<g id="{name}" transform="translate(20 {self.y})"><rect width="{w}" height="{h}" fill="#000" fill-opacity="0"/>{body}</g>')
        self.y += h + 4

    def frame(self, prefix, r, fill, opacity, edge=0.0, top=None, bottom=None, flare=0, margin=None, mask=False, pad=0, under=False):
        """Rounded frame. top/bottom: height of the corner rows (default r).
        pad: clear strip above and below.
        flare: width of the inverse curve drawn at the top of the side pieces (shown only when the top row is off).
        under: draw it upside down, for a panel at the bottom of the screen."""
        top, bottom = top or r, bottom or r
        w, mid = r + flare, 20
        p = prefix + "-" if prefix else ""
        f = f'{paint(fill)} fill-opacity="{opacity}"'
        # The 1px light edge is a filled shape: a stroke would make the piece's bounding box bigger.
        line = lambda d: f'<path d="{d}" fill="#fff" fill-opacity="{edge}"/>' if edge else ""
        flip = lambda s: f'<g transform="matrix(-1 0 0 1 {w} 0)">{s}</g>'
        i = r - 1
        tr = f'<path d="M0 0A{r} {r} 0 0 1 {r} {r}V{top}H0Z" {f}/>' + line(f"M0 0A{r} {r} 0 0 1 {r} {r}V{top}H{i}V{r}A{i} {i} 0 0 0 0 1Z")
        br = f'<path d="M0 0H{r}V{bottom-r}A{r} {r} 0 0 1 0 {bottom}Z" {f}/>' + line(f"M{r} 0V{bottom-r}A{r} {r} 0 0 1 0 {bottom}V{bottom-1}A{i} {i} 0 0 0 {i} {bottom-r}V0Z")
        if flare:
            c = flare
            rt = f'<path d="M0 0H{w}A{c} {c} 0 0 0 {r} {c}V{mid}H0Z" {f}/>' + line(f"M{w} 0A{c} {c} 0 0 0 {r} {c}V{mid}H{i}V{c}A{c+1} {c+1} 0 0 1 {w - (2*c+1)**.5:.3f} 0Z")
        else:
            rt = f'<rect width="{r}" height="{mid}" {f}/>' + line(f"M{i} 0H{r}V{mid}H{i}Z")
        bar = lambda hgt, y: f'<rect width="{mid}" height="{hgt}" {f}/>' + line(f"M0 {y}H{mid}v1H0Z")
        pieces = [("topright", w, top + pad, tr), ("right", w, mid, rt), ("bottomright", w, bottom + pad, br),
                  ("topleft", w, top + pad, flip(tr)), ("left", w, mid, flip(rt)), ("bottomleft", w, bottom + pad, flip(br)),
                  ("top", mid, top + pad, bar(top, 0)), ("bottom", mid, bottom + pad, bar(bottom, bottom - 1)),
                  ("center", mid, mid, f'<rect width="{mid}" height="{mid}" {f}/>')]
        if under:
            swap = lambda n: n.replace("top", "x").replace("bottom", "top").replace("x", "bottom")
            pieces = [(swap(n), pw, ph, f'<g transform="matrix(1 0 0 -1 0 {ph})">{body}</g>') for n, pw, ph, body in pieces]
        for name, pw, ph, body in pieces:
            if pad and "top" in name: body = f'<g transform="translate(0 {pad})">{body}</g>'
            self.piece(p + name, pw, ph, body)
        if mask:  # full-strength copy, so blur follows the exact outline
            self.frame("mask" + ("-" + prefix if prefix else ""), r, "#000", 1, top=top, bottom=bottom, flare=flare, under=under)
        if margin is not None:
            for side in ("top", "bottom"): self.hint(f"{p}hint-{side}-margin", 1, margin)
            for side in ("left", "right"): self.hint(f"{p}hint-{side}-margin", margin, 1)

    def save(self, path):
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(f'<svg xmlns="http://www.w3.org/2000/svg" width="100" height="{self.y}" viewBox="0 0 100 {self.y}">'
                        f'<style type="text/css" id="current-color-scheme">.ColorScheme-Highlight{{color:{ACCENT}}}</style>'
                        '<rect id="hint-stretch-borders" width="1" height="1" fill="#f0f" fill-opacity="0"/>' + "\n".join(self.out) + "</svg>\n")

style = dist / "desktoptheme/cove"

def panel(opacity):
    s = Svg(); s.y = 4
    s.frame("", 20, TINT, opacity, edge=.09, mask=True, margin=4)
    # Top panels are 40 high: 20 + 20 leaves no middle row, so the curve into the
    # screen edge only shows when a panel is attached to the edge.
    s.frame("north", 20, TINT, opacity, edge=.09, flare=16, mask=True, margin=4)
    # The dock: 48 (20 + 28) is the lowest it can be, for the smallest icons.
    s.frame("south", 20, TINT, opacity, edge=.09, bottom=28, flare=16, mask=True, margin=4, under=True)
    return s

def popup(opacity):
    s = Svg(); s.y = 4
    s.frame("", 24, TINT, opacity, edge=.10, mask=True, margin=8)
    return s

for folder, o in (("", GLASS), ("translucent/", GLASS), ("solid/", SOLID), ("opaque/", SOLID)):
    panel(o).save(style / f"{folder}widgets/panel-background.svg")
    popup(o).save(style / f"{folder}dialogs/background.svg")
    t = Svg(); t.y = 4
    t.frame("", 12, TINT, max(o, .88), edge=.10, mask=True, margin=6)
    t.save(style / f"{folder}widgets/tooltip.svg")

s = Svg(); s.y = 4  # headers and footers in popups: no separate band
for part in ("header", "footer"):
    s.frame(part, 6, "#000", 0)
for side in ("top", "bottom"): s.hint(f"hint-{side}-margin", 1, 6)
for side in ("left", "right"): s.hint(f"hint-{side}-margin", 6, 1)
s.save(style / "widgets/plasmoidheading.svg")

s = Svg(); s.y = 4  # list and menu selection
s.frame("normal", 10, "#fff", 0, margin=4)
s.frame("hover", 10, "#fff", .10, margin=4)
s.frame("selected", 10, ACCENT, .90, margin=4)
s.frame("selected+hover", 10, ACCENT, 1, margin=4)
s.save(style / "widgets/viewitem.svg")

s = Svg(); s.y = 4  # open widget in a panel, current tab in a popup
for part in ("", "north-", "south-", "east-", "west-"):
    s.frame(part + "active-tab", 10, "#fff", .13, margin=4, pad=4 if part else 0)
s.save(style / "widgets/tabbar.svg")

def task(s, state, back, mark="#fff", strength=0, side=14):
    """Dock item: a rounded backdrop, with a small bar under the icon.
    side: width of the end pieces, which decides how short the bar is."""
    mid, r, gap = 4, 12, 5  # gap: clear strip above and below
    f = f'fill="#fff" fill-opacity="{back}"'
    m = f'{paint(mark)} fill-opacity="{strength}"'
    flip = lambda b: f'<g transform="matrix(-1 0 0 1 {side} 0)">{b}</g>'
    e = side - r
    tr = f'<path d="M0 0H{e}A{r} {r} 0 0 1 {side} {r}H0Z" {f}/>'
    br = f'<path d="M0 0H{side}A{r} {r} 0 0 1 {e} {r}H0Z" {f}/>' + (f'<path d="M0 11A1.5 1.5 0 0 1 0 14Z" {m}/>' if strength else "")
    for n, w, h, b in (("topright", side, r, tr), ("topleft", side, r, flip(tr)), ("bottomright", side, r, br), ("bottomleft", side, r, flip(br)),
                       ("left", side, mid, f'<rect width="{side}" height="{mid}" {f}/>'), ("right", side, mid, f'<rect width="{side}" height="{mid}" {f}/>'),
                       ("top", mid, r, f'<rect width="{mid}" height="{r}" {f}/>'),
                       ("bottom", mid, r, f'<rect width="{mid}" height="{r}" {f}/>' + (f'<rect y="11" width="{mid}" height="3" {m}/>' if strength else "")),
                       ("center", mid, mid, f'<rect width="{mid}" height="{mid}" {f}/>')):
        if "top" in n: b = f'<g transform="translate(0 {gap})">{b}</g>'
        s.piece(f"{state}-{n}", w, h if h == mid else h + gap, b)
    for sd in ("top", "bottom"): s.hint(f"{state}-hint-{sd}-margin", 1, 6)
    for sd in ("left", "right"): s.hint(f"{state}-hint-{sd}-margin", 6, 1)

s = Svg(); s.y = 4
task(s, "normal", 0, strength=.6, side=22)
task(s, "minimized", 0, strength=.3, side=22)
task(s, "hover", .12)
task(s, "focus", .14, ACCENT, 1, side=16)
task(s, "attention", .14, ACCENT, 1, side=12)
task(s, "progress", .25)
s.save(style / "widgets/tasks.svg")

s = Svg(); s.y = 4  # the same without the bars, because the dock widget draws those in the accent color
for state, back in (("normal", 0), ("minimized", 0), ("hover", .12), ("focus", .14), ("attention", .14), ("progress", .25)):
    task(s, state, back)
s.save(style / "widgets/cove-tasks.svg")

fg = dict(ForegroundNormal="242,245,250", ForegroundInactive="160,168,182", ForegroundActive="61,139,253", ForegroundLink="61,139,253",
          ForegroundVisited="61,139,253", ForegroundNegative="240,82,82", ForegroundNeutral="200,206,216", ForegroundPositive="61,139,253",
          DecorationFocus="61,139,253", DecorationHover="61,139,253")
bg = {"Window": ("16,19,26", "24,28,37"), "Button": ("42,47,59", "34,38,48"), "View": ("20,24,32", "28,32,42"), "Tooltip": ("16,19,26", "24,28,37"),
      "Header": ("16,19,26", "24,28,37"), "Complementary": ("16,19,26", "24,28,37"), "Selection": ("61,139,253", "38,92,176")}
colors = ""
for group, (normal, alt) in bg.items():
    vals = dict(fg, BackgroundNormal=normal, BackgroundAlternate=alt)
    if group == "Selection":
        vals.update(ForegroundNormal="255,255,255", ForegroundInactive="225,235,250", ForegroundActive="255,255,255", ForegroundLink="255,255,255")
    colors += f"[Colors:{group}]\n" + "".join(f"{k}={v}\n" for k, v in sorted(vals.items())) + "\n"
(style / "colors").write_text(colors + "[General]\nName=Cove\nColorScheme=Cove\n")
(style / "plasmarc").write_text("[ContrastEffect]\nenabled=false\n\n[BlurBehindEffect]\nenabled=true\n\n[AdaptiveTransparency]\nenabled=true\n")
(style / "metadata.json").write_text(json.dumps({"KPlugin": {"Id": "cove", "Name": "Cove", "Description": "Dark glass with curved edges", "Version": "2.8",
    "License": "GPL-3.0-or-later", "Category": "", "EnabledByDefault": True}, "X-Plasma-API": "5.0"}, indent=2) + "\n")

# ---------------------------------------------------------------- widgets
def icon(name, dst, **kw):
    svg = (npm / f"lucide-static/icons/{name}.svg").read_text()
    svg = re.sub(r"<!--.*?-->", "", svg, flags=re.S).replace("currentColor", "#fff")
    for k, v in kw.items(): svg = svg.replace(f'{k}="{v[0]}"', f'{k}="{v[1]}"')
    dst.parent.mkdir(parents=True, exist_ok=True)
    dst.write_text(svg.strip() + "\n")

WEATHER = {"clear-day": "sun", "clear-night": "moon", "partly-cloudy-day": "cloud-sun", "partly-cloudy-night": "cloud-moon", "overcast": "cloud",
           "fog": "cloud-fog", "drizzle": "cloud-drizzle", "rain": "cloud-rain", "heavy-rain": "cloud-rain-wind", "snow": "snowflake", "thunderstorm": "cloud-lightning"}
WIDGETS = {
    "center": ("Cove Clock", "Clock, notifications, transfers, weather, system use and calendar in one glass island", "clock",
               ["chevron-left", "chevron-right", "music", "play", "pause", "skip-back", "skip-forward", "map-pin", "volume-1", "volume-2", "volume-x", "mic", "mic-off", "sun",
                "keyboard", "wifi", "wifi-off", "bluetooth", "video", "bell", "x", "circle-check", "circle-alert", "calendar", "plus"]),
    "dock": ("Cove Dock", "Hover zoom and launch bounce for the dock", "configure", []),
    "spaces": ("Cove Workspaces", "Workspace dots", "desktop", []),
    "quick": ("Cove Quick Settings", "Wi-Fi, Bluetooth, focus, night light, volume, brightness and battery", "configure",
              ["wifi", "wifi-off", "bluetooth", "bell", "bell-off", "moon", "volume-2", "volume-x", "sun", "lock", "power", "moon-star", "battery", "battery-charging", "sliders-horizontal"]),
    "media": ("Cove Media", "Cover, title and buttons of the media player", "applications-multimedia",
              ["music", "play", "pause", "skip-back", "skip-forward", "shuffle", "repeat", "repeat-1", "volume-2", "volume-x", "chevron-right"]),
    "styles": ("Cove Styles", "Blackbox styles for the islands and the dock", "preferences-desktop-theme", ["palette", "check", "plus", "image"]),
}
for name, (title, desc, ico, icons) in WIDGETS.items():
    out = dist / f"plasmoids/{ID}{name}"
    shutil.copytree(root / "src" / name, out)
    for q in (root / "src/shared").glob("*.qml"): shutil.copy(q, out / "contents/ui")
    for i in icons: icon(i, out / f"contents/icons/cove-{i}.svg")  # plain names like "lock" would load the system icon
    (out / "metadata.json").write_text(json.dumps({"KPlugin": {"Id": ID + name, "Name": title, "Description": desc, "Icon": ico, "Version": "2.8",
        "License": "GPL-3.0-or-later", "Category": "Windows and Tasks", "Authors": [{"Name": "jesterace"}]},
        "KPackageStructure": "Plasma/Applet", "X-Plasma-API-Minimum-Version": "6.0"}, indent=2) + "\n")
center = dist / f"plasmoids/{ID}center/contents"
for key, i in WEATHER.items(): icon(i, center / f"icons/cove-weather-{key}.svg")
(center / "scripts").mkdir()
for script in ("weather.py", "camera.py", "agenda.py", "vendor/rrule.py"): shutil.copy(root / "tools" / script, center / "scripts")
icon("layout-grid", dist / f"plasmoids/{ID}spaces/contents/icons/launcher.svg", viewBox=("0 0 24 24", "-5 -5 34 34"))

# ---------------------------------------------------------------- font
from fontTools.ttLib import TTFont
from fontTools.varLib import instancer
(dist / "fonts").mkdir()
src = npm / "@fontsource-variable/outfit/files/outfit-latin-wght-normal.woff2"
for weight, wname in ((300, "Light"), (400, "Regular"), (500, "Medium"), (600, "SemiBold")):
    font = instancer.instantiateVariableFont(TTFont(src), {"wght": weight})
    font.flavor = None
    family = "Outfit"
    for rec in list(font["name"].names):
        if rec.nameID in (16, 17, 21, 22, 25): font["name"].removeNames(nameID=rec.nameID)
    ribbi = wname == "Regular"
    font["name"].setName(family if ribbi else f"{family} {wname}", 1, 3, 1, 0x409)
    font["name"].setName("Regular", 2, 3, 1, 0x409)
    font["name"].setName(f"{family} {wname}", 4, 3, 1, 0x409)
    font["name"].setName(f"{family}-{wname}", 6, 3, 1, 0x409)
    if not ribbi:
        font["name"].setName(family, 16, 3, 1, 0x409)
        font["name"].setName(wname, 17, 3, 1, 0x409)
    font["OS/2"].usWeightClass = weight
    font.save(dist / f"fonts/Outfit-{wname}.ttf")
print("built", dist)
