"""Builds a FigCraft file from recorded screens (#831). See README.md.

  build.py RECORDINGS FOLDER ["02 Ledger rows and entry" ...]

Makes FOLDER/<session>.figcraft for the sessions named, or all of them, laid
out as plan.py says. It never writes over a file that is there: that one may
hold the owner's changes.
"""

import json
import os
import re
import subprocess
import sys
import threading
from concurrent.futures import ThreadPoolExecutor

from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.transformPen import TransformPen
from fontTools.ttLib import TTFont

from plan import KIT, SESSIONS

CLI = "/Applications/FigCraft.app/Contents/MacOS/figcraft-cli"
HERE = os.path.dirname(os.path.abspath(__file__))
APP = os.path.dirname(os.path.dirname(HERE))
FLUTTER = os.environ.get("FLUTTER_ROOT", "/opt/homebrew/share/flutter")
FONTS = {
    "Onest": f"{APP}/assets/fonts/Onest-Variable.ttf",
    "Manrope": f"{APP}/assets/fonts/Manrope-Variable.ttf",
    "BetterBudget Symbols": f"{APP}/assets/fonts/BetterBudgetSymbols.ttf",
}
ICONS = f"{FLUTTER}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf"

_fonts = {k: TTFont(v) for k, v in FONTS.items()}
_cmaps = {k: f.getBestCmap() for k, f in _fonts.items()}
_icons = TTFont(ICONS)
_icon_glyphs, _icon_cmap = _icons.getGlyphSet(), _icons.getBestCmap()
_icon_em, _icon_up = _icons["head"].unitsPerEm, _icons["hhea"].ascent
_icon_names = {}


def icon_names():
    """Material's name for each icon's code, from Flutter's own list."""
    if not _icon_names:
        src = open(f"{FLUTTER}/packages/flutter/lib/src/material/icons.dart").read()
        for n, c in re.findall(r"IconData (\w+) = IconData\(\s*0x([0-9a-f]+)", src):
            _icon_names.setdefault(int(c, 16), n)
    return _icon_names


BY_COLOR = threading.local()


def paint(c):
    """The palette's name for a color when it has one, so changing the name's
    color in FigCraft changes it everywhere in the file."""
    if c is None:
        return None
    n = BY_COLOR.names.get(c)
    return {"$var": n} if n else c


def simplify(pts, tol=0.04):
    if len(pts) < 3:
        return pts
    keep = [False] * len(pts)
    keep[0] = keep[-1] = True
    stack = [(0, len(pts) - 1)]
    while stack:
        a, b = stack.pop()
        (x1, y1), (x2, y2) = pts[a], pts[b]
        dx, dy = x2 - x1, y2 - y1
        n = (dx * dx + dy * dy) ** 0.5
        far, at = tol, None
        for i in range(a + 1, b):
            px, py = pts[i]
            d = (
                abs(dy * (px - x1) - dx * (py - y1)) / n
                if n > 1e-9
                else ((px - x1) ** 2 + (py - y1) ** 2) ** 0.5
            )
            if d > far:
                far, at = d, i
        if at is not None:
            keep[at] = True
            stack += [(a, at), (at, b)]
    return [p for p, k in zip(pts, keep) if k]


def parse(d):
    subs = []
    for part in d.split("M")[1:]:
        closed = "Z" in part
        subs.append(([tuple(map(float, p.split())) for p in part.replace("Z", "").split("L")], closed))
    return subs


def write(subs, ox, oy):
    out = []
    for pts, closed in subs:
        half = len(pts) // 2
        pts = simplify(pts[: half + 1])[:-1] + simplify(pts[half:]) if closed and half > 1 else simplify(pts)
        out.append("M" + " L".join(f"{x - ox:.2f} {y - oy:.2f}" for x, y in pts) + (" Z" if closed else ""))
    return " ".join(out)


def effects(l):
    e = [
        {"type": "dropShadow", "color": s["c"], "offset": [s["x"], s["y"]], "radius": s["blur"], "spread": s["spread"]}
        for s in l.get("shadows") or []
    ]
    if l.get("blur"):
        e.append({"type": "layerBlur", "radius": l["blur"] * 2})
    return e


def gradient(g):
    return {
        "type": "linearGradient",
        "from": g["from"],
        "to": g["to"],
        "stops": [{"position": p, "color": c} for p, c in g["stops"]],
    }


def screen(rec, shot):
    d = json.load(open(f"{rec}/{shot}.json"))
    as_mac(d["layers"])
    return d


def as_mac(layers):
    """A test draws the search box's shortcut as Windows has it, "Ctrl F". On
    a Mac it is the command sign, and the box's words have the room it leaves.
    Nothing else on the Ledger differs (`ledger_mac` in scenes_test.dart)."""
    for i, l in enumerate(layers):
        kids = l.get("children", [])
        if l["k"] != "frame" or not kids or [r["t"] for r in kids[0].get("runs", [])] != ["Ctrl "]:
            as_mac(kids)
            continue
        ctrl, size = kids[0], 11.0
        less = ctrl["w"] - size
        l["x"], l["w"] = l["x"] + less, l["w"] - less
        x, y = ctrl["x"] + less, ctrl["cy"] - size / 2
        run = {**ctrl["runs"][0], "t": "\U000f0344", "f": "MaterialIcons", "s": size, "ls": 0.0}
        ctrl.update(x=x, y=y, w=size, h=size, runs=[run], wide=size, longest=size, base=size,
                    cx=x + size / 2, cy=y + size / 2, uw=size, uh=size)
        for q in layers[i + 1:i + 2]:
            if q["k"] == "text" and q.get("cut"):
                q["w"] += less
                q["uw"] += less
                q["cx"] += less / 2
                if q["wide"] <= q["w"]:
                    q.update(cut=False, longest=q["wide"], y=q["y"] + 1, cy=q["cy"] + 1)


def first_words(l):
    if l["k"] == "text" and l["runs"][0]["f"] != "MaterialIcons":
        return "".join(r["t"] for r in l["runs"]).strip()
    for c in l.get("children", []):
        w = first_words(c)
        if w:
            return w
    return ""


def name_of(l):
    """What it says on screen, then where it comes from in the code."""
    words = first_words(l).replace("\n", " ")[:32]
    src = " ".join(x for x in (l.get("widget"), l.get("key") and f"[{l['key']}]") if x)
    if l["k"] in ("path", "rect", "ellipse"):
        words = "line" if l.get("stroke") else "shape"
    if l["k"] == "image":
        words = "picture"
    return " · ".join(x for x in (words, src) if x) or "group"


def runs_of(l):
    """The words' runs, with a sign the font lacks in the font the app takes
    it from."""
    out = []
    for r in l["runs"]:
        fam = r["f"] or "Onest"
        for ch in r["t"]:
            f = fam
            if fam in _cmaps and ord(ch) >= 32 and ord(ch) not in _cmaps[fam]:
                f = next((o for o in ("Manrope", "BetterBudget Symbols") if ord(ch) in _cmaps[o]), fam)
            if out and out[-1][1] is r and out[-1][2] == f:
                out[-1][0] += ch
            else:
                out.append([ch, r, f])
    return out


def style(r, fam):
    p = {
        "fontFamily": fam,
        "fontSize": round(r["s"], 3),
        "fontWeight": r["w"],
        "letterSpacing": round(r["ls"], 3),
    }
    return p


class Maker:
    def __init__(self):
        # Done once the layers have ids, by the path of child indexes to each.
        self.restyle = {}
        self.pictures = {}

    def layer(self, l, ox, oy, at):
        x, y = l["x"] - ox, l["y"] - oy
        n = {"x": round(x, 3), "y": round(y, 3), "name": name_of(l)}
        p = n["props"] = {}
        k = l["k"]
        if k == "text":
            return self.text(l, n, ox, oy, at)
        n["width"], n["height"] = max(l["w"], 0.01), max(l["h"], 0.01)
        if k == "image":
            n["type"] = "rectangle"
            p["fills"] = []
            if l.get("png"):
                self.pictures[at] = l["png"]
            return n
        if k == "path":
            n = {"type": "vector", "path": write(parse(l["d"]), ox, oy), "name": n["name"], "props": p}
        elif k == "ellipse":
            n["type"] = "ellipse"
        elif k == "rect":
            n["type"] = "rectangle"
        else:
            n["type"] = "frame"
            p["clip"] = bool(l.get("clip"))
        if l.get("gradient"):
            p["fills"] = ([l["fill"]] if l.get("fill") and k == "frame" else []) + [gradient(l["gradient"])]
            if l.get("stroke"):
                p["strokes"], p["fills"] = p["fills"], []
        else:
            p["fill"] = paint(l.get("fill"))
        if l.get("stroke"):
            if not l.get("gradient"):
                p["stroke"] = paint(l["stroke"])
            p["strokeWeight"], p["strokeAlign"] = l["sw"], "center"
            if l.get("cap"):
                p["strokeCap"] = l["cap"]
            if l.get("join"):
                p["strokeJoin"] = l["join"]
        r = l.get("radius")
        if r and k != "path":
            half = min(l["w"], l["h"]) / 2
            p["cornerRadius"] = [min(q, half) for q in r] if isinstance(r, list) else min(r, half)
        b = l.get("border")
        if b and b["w"] > 0:
            p["stroke"], p["strokeWeight"] = paint(b["c"]), b["w"]
            p["strokeAlign"] = {0: "center", 1: "outside"}.get(b.get("align", -1), "inside")
        sides = [x for x in l.get("sides") or [] if x and x["w"] > 0]
        if sides and len({x["c"] for x in sides}) == 1:
            p["stroke"], p["strokeAlign"] = paint(sides[0]["c"]), "inside"
            for x, side in zip(l["sides"], ("Top", "Right", "Bottom", "Left")):
                p[f"stroke{side}Weight"] = x["w"] if x else 0
            l["sides"] = None
        if l.get("opacity") is not None:
            p["opacity"] = l["opacity"]
        e = effects(l)
        if e:
            p["effects"] = e
        if k == "frame":
            kids = [self.layer(c, l["x"], l["y"], at + (i,)) for i, c in enumerate(self.join(l))]
            if kids:
                n["children"] = kids
        return n

    def join(self, l):
        """Dashes drawn one by one are one line."""
        out = []
        for c in l.get("children", []):
            q = out[-1] if out else None
            same = ("stroke", "sw", "fill", "cap", "blur", "gradient")
            if (
                q and c["k"] == q["k"] == "path" and c.get("stroke") and not c.get("gradient")
                and all(c.get(s) == q.get(s) for s in same)
            ):
                q["d"] += " " + c["d"]
            else:
                out.append(dict(c))
        if l.get("sides"):
            w, h = l["w"], l["h"]
            for s, (x, y, bw, bh) in zip(l["sides"], self.edges(l["sides"], w, h)):
                if s and s["w"] > 0:
                    out.insert(0, {"k": "rect", "x": l["x"] + x, "y": l["y"] + y, "w": bw, "h": bh, "fill": s["c"], "radius": 0})
        return out

    @staticmethod
    def edges(sides, w, h):
        t, r, b, l = [(s or {}).get("w", 0) for s in sides]
        return [(0, 0, w, t), (w - r, 0, r, h), (0, h - b, w, b), (0, 0, l, h)]

    def text(self, l, n, ox, oy, at):
        p = n["props"]
        r0 = l["runs"][0]
        if r0["f"] == "MaterialIcons":
            return self.icon(l, n, ox, oy)
        runs = runs_of(l)
        words = "".join(r[0] for r in runs)
        # The style most of the words have is the layer's own; the rest are ranges.
        by = {}
        for t, r, f in runs:
            by[(id(r), f)] = by.get((id(r), f), 0) + len(t)
        main = max(by, key=by.get)
        mt, mr, mf = next(q for q in runs if (id(q[1]), q[2]) == main)
        n.update(type="text", text=words)
        p.update(style(mr, mf))
        p["fill"] = paint(mr["c"])
        lines = max(1, l["lines"])
        lh = l["h"] / lines
        p["lineHeight"] = round(lh, 3)
        p["features"] = {"tnum": True} if mr.get("tab") else {}
        if mr.get("under"):
            p["textDecoration"] = "underline"
        if mr.get("strike"):
            p["textDecoration"] = "strikethrough"
        p["textAlign"] = l["align"]
        # The app sets a line by its baseline; FigCraft centers it in its height.
        if l.get("base") and mf in _fonts:
            # Of several fonts or sizes on a line, the one that sits lowest counts.
            first = runs if lines == 1 else [q for q in runs if q[2] == mf] or runs
            sits = []
            for _, r, f in first:
                if f in _fonts:
                    h, em = _fonts[f]["hhea"], _fonts[f]["head"].unitsPerEm
                    sits.append((lh + (h.ascent + h.descent) / em * r["s"]) / 2)
            n["y"] = round(n["y"] + l["base"] - max(sits), 3)
        if l.get("cut") and lines == 1:
            p["textAutoResize"], p["maxLines"] = "truncate", 1
            n["width"] = l["w"]
        elif lines > 1:
            p["textAutoResize"] = "height"
            # As wide as its longest line, so it wraps where the app does.
            n["width"] = min(l["w"], l.get("longest", l["w"])) + 1
            if l["align"] == "center":
                n["x"] = round(n["x"] + (l["w"] - n["width"]) / 2, 3)
            elif l["align"] == "right":
                n["x"] = round(n["x"] + l["w"] - n["width"], 3)
            if l.get("cut"):
                p["textAutoResize"], p["maxLines"] = "truncate", lines
        elif l["align"] != "left" and l["w"] > l["wide"] + 1:
            p["textAutoResize"] = "height"
            n["width"] = l["w"]
        else:
            p["textAutoResize"] = "widthAndHeight"
        steps, i = [], 0
        for t, r, f in runs:
            j = i + len(t)
            if (id(r), f) != main:
                s = {**style(r, f), "start": i, "end": j}
                if r["c"] != mr["c"]:
                    s["textFills"] = [r["c"]]
                if r.get("under") and not mr.get("under"):
                    s["textDecoration"] = "underline"
                steps.append(s)
            i = j
        if steps:
            self.restyle[at] = steps
        return n

    def icon(self, l, n, ox, oy):
        r = l["runs"][0]
        code = ord(r["t"][0])
        glyph = _icon_cmap.get(code)
        size = r["s"]
        k = size / _icon_em
        # Centered in its box, as Icon does.
        left = l["cx"] - size / 2 - ox if "cx" in l else l["x"] - ox
        top = l["cy"] - size / 2 - oy if "cy" in l else l["y"] - oy
        pen = SVGPathPen(_icon_glyphs, ntos=lambda v: f"{v:.3f}")
        _icon_glyphs[glyph].draw(TransformPen(pen, (k, 0, 0, -k, left, top + _icon_up * k)))
        if abs(l.get("turn", 0)) > 0.5:
            import math

            a = math.radians(l["turn"])
            c, s = math.cos(a), math.sin(a)
            cx, cy = left + size / 2, top + size / 2
            pen = SVGPathPen(_icon_glyphs, ntos=lambda v: f"{v:.3f}")
            turn = TransformPen(pen, (c, s, -s, c, cx - c * cx + s * cy, cy - s * cx - c * cy))
            _icon_glyphs[glyph].draw(TransformPen(turn, (k, 0, 0, -k, left, top + _icon_up * k)))
        src = l.get("widget") or ""
        nm = icon_names().get(code, hex(code))
        return {
            "type": "vector",
            "path": pen.getCommands(),
            "name": " · ".join(x for x in (f"icon {nm}", src) if x),
            "props": {"fill": paint(r["c"])},
        }


def run(steps, out, into=None):
    path = out + ".steps.json"
    json.dump(steps, open(path, "w"))
    root = os.path.dirname(os.path.abspath(out))
    cmd = [CLI, "run", path, "--out", out, "--automation-read-root", root, "--automation-write-root", root]
    if into:
        cmd += ["--in", into, "--in-place"]
    got = subprocess.run(cmd, capture_output=True, text=True)
    os.remove(path)
    if got.returncode:
        sys.exit((got.stdout[-1500:] + got.stderr[-1500:]) or "FigCraft failed")
    return [json.loads(s) for s in got.stdout.splitlines() if s.startswith("{")]


def label(text, x, y, size, weight=400):
    return {"command": "text.create", "params": {
        "text": text, "x": x, "y": y, "select": False,
        "props": {"fontFamily": "Onest", "fontSize": size, "fontWeight": weight, "fill": "#8a94a6"}}}


def pieces(rec, shot, widget, which=None):
    """The first few of a widget on a recorded screen, each with its layers."""
    found = {}

    def look(layers, dim=1):
        for l in layers:
            mine = [w for w in l.get("in", []) if w.split(" ")[0] == widget]
            if mine:
                # What dims a piece may lie outside it.
                if dim < 1:
                    l = {**l, "k": "frame", "opacity": dim, "children": [l]} if l["k"] != "frame" else {**l, "opacity": dim * (l.get("opacity") or 1)}
                found.setdefault(mine[-1], []).append(l)
            else:
                look(l.get("children", []), dim * (l.get("opacity") or 1))

    look(screen(rec, shot)["layers"])
    out, seen = [], set()
    for layers in found.values():
        x, y = min(l["x"] for l in layers), min(l["y"] for l in layers)
        w = max(l["x"] + l["w"] for l in layers) - x
        h = max(l["y"] + l["h"] for l in layers) - y
        what = first_words({"k": "frame", "children": layers})
        # Without words, two bars filled to different lengths are two pieces.
        same = what or json.dumps([(c.get("fill"), round(c["w"])) for l in layers for c in [l, *l.get("children", [])]])
        if (same, round(w)) in seen or w < 4:
            continue
        seen.add((same, round(w)))
        out.append((what, {"k": "frame", "x": x, "y": y, "w": w, "h": h, "children": layers}))
    return out[:4] if which is None else [out[i] for i in which]


def kit(rec, y, steps, frames, colors):
    steps.append(label("Colors: change one here and it changes in the whole file", 0, y, 22))
    for i, c in enumerate(colors):
        x, top = (i % 11) * 150, y + 44 + (i // 11) * 150
        steps.append({"command": "node.create", "params": {
            "type": "rectangle", "x": x, "y": top, "width": 120, "height": 80, "name": f"color {c}", "select": False,
            "props": {"fill": {"$var": c}, "cornerRadius": 12, "stroke": "#8a94a6", "strokeWeight": 1}}})
        steps.append(label(c, x, top + 88, 16))
    y += 44 + 150 * ((len(colors) + 10) // 11) + 60
    for title, parts in KIT:
        steps.append(label(title, 0, y, 22))
        y += 44
        x = tall = 0
        for shot, widget, *which in parts:
            got = pieces(rec, shot, widget, *which)
            if not got:
                print(f"  Kit: no {widget} on {shot}")
            for what, piece in got:
                # On the app's own ground, or light words are lost on the page.
                pad = 16
                piece = {**piece, "x": piece["x"] - pad, "y": piece["y"] - pad,
                         "w": piece["w"] + 2 * pad, "h": piece["h"] + 2 * pad}
                if x and x + piece["w"] > 1700:
                    x, y, tall = 0, y + tall + 40, 0
                m = Maker()
                f = m.layer(piece, piece["x"], piece["y"], ())
                f.update(x=x, y=y, name=f"Kit · {what or widget} · {widget}", select=False)
                f["props"].update(fill={"$var": {"Sidebar pieces": "side", "Fields": "card", "Lists": "card"}.get(title, "panel")}, cornerRadius=8)
                frames.append((len(steps), None, m))
                steps.append({"command": "node.create", "params": f})
                x += piece["w"] + 40
                tall = max(tall, piece["h"])
        y += tall + 70
    return y


def session(rec, folder, name):
    out = os.path.join(folder, f"{name}.figcraft")
    if os.path.exists(out):
        return f"{name}: there already, left alone"
    first = next(s if isinstance(s, str) else s[0] for _, ss in SESSIONS[name] for s in ss if s != "@kit")
    look = json.load(open(f"{rec}/{first}.json"))
    colors, light = look["colors"], look["light"]
    BY_COLOR.names = {}
    for k, v in colors.items():
        BY_COLOR.names.setdefault(v, k)
    here = os.path.join(folder, f".{name}")
    os.makedirs(here, exist_ok=True)
    for f in FONTS.values():  # FigCraft reads only from the folder it may use
        subprocess.run(["cp", f, here], check=True)
    fonts = [{"command": "text.loadFont", "params": {"path": f"{here}/{os.path.basename(f)}"}} for f in FONTS.values()]
    steps = fonts + [
        {"command": "variable.createCollection", "params": {"name": "Colors", "modes": ["Dark", "Light"]}},
    ] + [
        {"command": "variable.create", "params": {
            "collection": "Colors", "name": k, "type": "color", "values": {"Dark": v, "Light": light[k]}}}
        for k, v in colors.items()
    ]
    frames, y = [], 0
    for row, screens in SESSIONS[name]:
        steps.append(label(row, 0, y, 48, 600))
        y += 100
        if screens == ["@kit"]:
            y = kit(rec, y, steps, frames, colors) + 130
            continue
        x = tall = 0
        for s in screens:
            shot, title = (s, row.split(". ", 1)[-1]) if isinstance(s, str) else s
            d = screen(rec, shot)
            steps.append(label(title, x, y, 22))
            m = Maker()
            whole = {"k": "frame", "x": 0, "y": 0, "w": d["w"], "h": d["h"], "children": d["layers"], "clip": True}
            f = m.layer(whole, 0, 0, ())
            number = "" if title[:1].isdigit() else row.split(" ")[0] + " "
            f.update(x=x, y=y + 44, name=f"{number}{title} · {shot}", select=False)
            f["props"]["fill"] = {"$var": "ground"}
            frames.append((len(steps), shot, m))
            steps.append({"command": "node.create", "params": f})
            x += d["w"] + 120
            tall = max(tall, d["h"])
        y += 44 + tall + 200
    work = f"{here}/{name}.figcraft"  # FigCraft keeps this as the document's name
    got = run(steps, work)
    more, ids = list(fonts), []
    for i, shot, m in frames:
        tree = got[i]["result"]
        if shot:
            ids.append((tree["id"], shot))

        def at_path(at):
            n = tree
            for j in at:
                n = n["children"][j]
            return n["id"]

        for at, st in m.restyle.items():
            more += [{"command": "text.style", "params": {"id": at_path(at), **s}} for s in st]
        for at, png in m.pictures.items():
            more.append({"command": "image.place", "params": {"target": at_path(at), "data": png, "mode": "fill"}})
    run(more, work, into=work)
    os.rename(work, out)
    os.makedirs(out + ".check", exist_ok=True)
    json.dump(ids, open(f"{out}.check/frames.json", "w"))
    for f in FONTS.values():
        os.remove(f"{here}/{os.path.basename(f)}")
    os.rmdir(here)
    return f"{name}: {len(ids)} screens"


def main(rec, folder, *names):
    folder = os.path.abspath(folder)
    os.makedirs(folder, exist_ok=True)
    with ThreadPoolExecutor(6) as pool:
        for said in pool.map(lambda n: session(rec, folder, n), names or list(SESSIONS)):
            print(said, flush=True)


if __name__ == "__main__":
    main(*sys.argv[1:])
