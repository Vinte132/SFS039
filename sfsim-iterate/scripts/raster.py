"""Rasterize sfsim display lists + world snapshots into PNG tiles and contact sheets (Pillow + numpy)."""
import math, os
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
FONT_DIRS = [os.path.join(HERE, "..", "assets", "fonts"), "/usr/share/fonts/truetype/dejavu", "/usr/share/fonts/TTF", "/usr/share/fonts/dejavu", "/usr/share/fonts/truetype"]
_fonts = {}


def font(size, bold=False):
    size = max(6, min(256, int(round(size))))
    key = (size, bold)
    if key in _fonts:
        return _fonts[key]
    names = ["DejaVuSans-Bold.ttf"] if bold else ["DejaVuSans.ttf"]
    f = None
    for d in FONT_DIRS:
        for n in names:
            p = os.path.join(d, n)
            if os.path.exists(p):
                f = ImageFont.truetype(p, size)
                break
        if f:
            break
    if f is None:
        f = ImageFont.load_default()
    _fonts[key] = f
    return f


def col(c):
    return tuple(int(max(0, min(255, round(x)))) for x in (list(c) + [255] * 4)[:4])


def xf(m, x, y):
    if not m:
        return x, y
    return m[0] * x + m[1] * y + m[4], m[2] * x + m[3] * y + m[5]


def rect_pts(op):
    x, y, w, h = op["x"], op["y"], op["w"], op["h"]
    pts = [(x, y), (x + w, y), (x + w, y + h), (x, y + h)]
    if op.get("rot"):
        cx, cy = op["cx"], op["cy"]
        a = math.radians(-op["rot"])
        ca, sa = math.cos(a), math.sin(a)
        pts = [(cx + (px - cx) * ca - (py - cy) * sa, cy + (px - cx) * sa + (py - cy) * ca) for px, py in pts]
    return [xf(op.get("m"), px, py) for px, py in pts]


def is_axis(m):
    return not m or (abs(m[1]) < 1e-9 and abs(m[2]) < 1e-9)


def checker(w, h, label):
    w, h = max(1, int(w)), max(1, int(h))
    im = Image.new("RGBA", (w, h), (90, 0, 90, 255))
    d = ImageDraw.Draw(im)
    s = max(4, min(w, h) // 8)
    for y in range(0, h, s):
        for x in range(0, w, s):
            if (x // s + y // s) % 2 == 0:
                d.rectangle([x, y, x + s - 1, y + s - 1], fill=(20, 20, 20, 255))
    if w > 40 and h > 14:
        d.text((3, 2), label[:max(4, w // 7)], fill=(255, 255, 255, 255), font=font(max(8, min(14, h // 4))))
    return im


class Raster:
    def __init__(self, frame_surfaces, ss=1):
        self.surfaces = frame_surfaces  # dict name -> {w,h,ops}
        self.cache = {}

    def surface(self, name, bg=None):
        if name in self.cache:
            return self.cache[name]
        s = self.surfaces.get(name)
        if not s:
            return None
        im = Image.new("RGBA", (int(s["w"]), int(s["h"])), bg or (0, 0, 0, 0))
        self.draw_ops(im, s["ops"])
        self.cache[name] = im
        return im

    def draw_ops(self, im, ops):
        d = ImageDraw.Draw(im, "RGBA")
        W, H = im.size
        for op in ops:
            try:
                if op.get("s"):
                    x1, y1, x2, y2 = op["s"]
                    layer = Image.new("RGBA", im.size, (0, 0, 0, 0))
                    self.draw_op(layer, ImageDraw.Draw(layer, "RGBA"), op)
                    mask = Image.new("L", im.size, 0)
                    ImageDraw.Draw(mask).rectangle([x1, y1, x2 - 1, y2 - 1], fill=255)
                    clipped = Image.new("RGBA", im.size, (0, 0, 0, 0))
                    clipped.paste(layer, (0, 0), mask)
                    im.alpha_composite(clipped)
                    d = ImageDraw.Draw(im, "RGBA")
                else:
                    self.draw_op(im, d, op)
            except Exception:
                continue

    def draw_op(self, im, d, op):
        o = op["o"]
        c = col(op.get("c", (255, 255, 255, 255)))
        m = op.get("m")
        if o == "rect":
            tex = op.get("tex")
            pts = rect_pts(op)
            if tex and tex != "__notex":
                xs, ys = [p[0] for p in pts], [p[1] for p in pts]
                bw, bh = int(max(xs) - min(xs)), int(max(ys) - min(ys))
                if bw <= 0 or bh <= 0 or bw > 4096 or bh > 4096:
                    return
                if tex.startswith("rt:"):
                    src = self.surface("rt:" + tex[3:])
                    if src is None:
                        src = checker(bw, bh, tex)
                    else:
                        uv = op.get("uv")
                        if uv:
                            sw, sh = src.size
                            src = src.crop((int(uv[0] * sw), int(uv[1] * sh), max(int(uv[0] * sw) + 1, int(uv[2] * sw)), max(int(uv[1] * sh) + 1, int(uv[3] * sh))))
                else:
                    src = checker(bw, bh, tex.replace("mat:", ""))
                src = src.resize((bw, bh))
                if c != (255, 255, 255, 255):
                    tint = Image.new("RGBA", src.size, c[:3] + (255,))
                    src = Image.composite(Image.blend(src, tint, 0.0), src, src) if c[:3] == (255, 255, 255) else Image.blend(src.convert("RGBA"), tint, 0.35)
                    if c[3] < 255:
                        a = src.getchannel("A").point(lambda v: v * c[3] // 255)
                        src.putalpha(a)
                if op.get("rot"):
                    src = src.rotate(op["rot"], expand=True)
                im.alpha_composite(src, (int(min(xs)), int(min(ys))))
                return
            if is_axis(m) and not op.get("rot"):
                x0, y0 = min(p[0] for p in pts), min(p[1] for p in pts)
                x1, y1 = max(p[0] for p in pts), max(p[1] for p in pts)
                if x1 - x0 >= 0.5 and y1 - y0 >= 0.5:
                    d.rectangle([x0, y0, x1 - 1, y1 - 1], fill=c)
            else:
                d.polygon(pts, fill=c)
        elif o == "outline":
            th = max(1, int(op.get("th", 1)))
            pts = rect_pts(op)
            if is_axis(m):
                x0, y0 = pts[0]
                x1, y1 = pts[2]
                d.rectangle([min(x0, x1), min(y0, y1), max(x0, x1) - 1, max(y0, y1) - 1], outline=c, width=th)
            else:
                d.line(pts + [pts[0]], fill=c, width=th)
        elif o == "rrect":
            pts = rect_pts(op)
            x0, y0 = min(p[0] for p in pts), min(p[1] for p in pts)
            x1, y1 = max(p[0] for p in pts), max(p[1] for p in pts)
            sc = math.sqrt(abs(m[0] * m[3] - m[1] * m[2])) if m else 1
            r = max(0, min(op.get("rad", 0) * sc, (x1 - x0) / 2, (y1 - y0) / 2))
            if x1 - x0 < 1 or y1 - y0 < 1:
                return
            k = op.get("k", [True] * 4)
            d.rounded_rectangle([x0, y0, x1 - 1, y1 - 1], radius=r, fill=c, corners=(k[0], k[1], k[3], k[2]))
        elif o == "circle":
            x, y = xf(m, op["x"], op["y"])
            sc = math.sqrt(abs(m[0] * m[3] - m[1] * m[2])) if m else 1
            r = op["r"] * sc
            if op.get("fill"):
                d.ellipse([x - r, y - r, x + r, y + r], fill=c)
            else:
                d.ellipse([x - r, y - r, x + r, y + r], outline=c, width=1)
        elif o == "line":
            a = xf(m, op["x1"], op["y1"])
            b = xf(m, op["x2"], op["y2"])
            d.line([a, b], fill=c, width=1)
        elif o == "poly":
            p = op["p"]
            pts = [xf(m, p[i], p[i + 1]) for i in range(0, len(p) - 1, 2)]
            if len(pts) >= 3:
                d.polygon(pts, fill=c)
        elif o == "text":
            self.draw_text(im, d, op, c)

    def draw_text(self, im, d, op, c):
        m = op.get("m")
        size = op.get("size", 13)
        lines = op["text"].split("\n")
        f = font(size * 0.92, op.get("bold"))
        # fit glyphs to the engine's width metric so pictures agree with LAYOUT checks and getTextSize()
        longest = max(lines, key=len) if lines else ""
        if longest and op.get("w"):
            pw = f.getlength(longest)
            if pw > op["w"] * 1.02:
                f = font(size * 0.92 * op["w"] / pw, op.get("bold"))
        if is_axis(m) and (not m or abs(m[0] - 1) < 1e-6 and abs(m[3] - 1) < 1e-6):
            x, y = xf(m, op["x"], op["y"])
            for i, line in enumerate(lines):
                if op.get("ow") and op.get("oc"):
                    d.text((x, y + i * size), line, font=f, fill=col(op["oc"]), stroke_width=int(op["ow"]), stroke_fill=col(op["oc"]))
                d.text((x, y + i * size), line, font=f, fill=c)
            return
        # transformed text: draw on its own layer then affine-map into the surface
        tw, th = max(1, int(op["w"] + 4)), max(1, int(op["h"] + 4))
        if tw * th > 4_000_000:
            return
        layer = Image.new("RGBA", (tw, th), (0, 0, 0, 0))
        ld = ImageDraw.Draw(layer)
        for i, line in enumerate(lines):
            ld.text((0, i * size), line, font=f, fill=c)
        a, b, cc, dd, e, ff = m
        # forward: X = a*(x+ox) + b*(y+oy) + e ; need inverse for Image.transform
        ox, oy = op["x"], op["y"]
        det = a * dd - b * cc
        if abs(det) < 1e-9:
            return
        ia, ib, ic, idd = dd / det, -b / det, -cc / det, a / det
        tx, ty = a * ox + b * oy + e, cc * ox + dd * oy + ff
        W, H = im.size
        out = layer.transform((W, H), Image.AFFINE, (ia, ib, -(ia * tx + ib * ty), ic, idd, -(ic * tx + idd * ty)), resample=Image.BILINEAR)
        im.alpha_composite(out)


# ----------------------------------------------------------------------------------------- 3D world view
def a2m(p, y, r):
    p, y, r = math.radians(p), math.radians(y), math.radians(r)
    sp, cp, sy, cy, sr, cr = math.sin(p), math.cos(p), math.sin(y), math.cos(y), math.sin(r), math.cos(r)
    f = (cp * cy, cp * sy, -sp)
    rt = (-sr * sp * cy + cr * sy, -sr * sp * sy - cr * cy, -sr * cp)
    u = (cr * sp * cy + sr * sy, cr * sp * sy - sr * cy, cr * cp)
    return f, rt, u


def vsub(a, b): return (a[0] - b[0], a[1] - b[1], a[2] - b[2])
def vdot(a, b): return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def ang_list(a):
    if isinstance(a, dict):
        return [a.get("p", 0), a.get("y", 0), a.get("r", 0)]
    return a


def vec_list(v):
    if isinstance(v, dict):
        return [v.get("x", 0), v.get("y", 0), v.get("z", 0)]
    return v


def render_world(snap, W=640, H=400, mode="auto"):
    ents = [e for e in snap.get("ents", []) if not e.get("nd") and e.get("c", [255] * 4)[3] > 0]
    show = [e for e in ents if e["k"] != "player"]
    # camera
    cam_label = "overview"
    source_fov = False
    if mode in ("camera", "auto") and snap.get("camera") and snap["camera"].get("origin") is not None:
        eye = vec_list(snap["camera"]["origin"])
        ang = ang_list(snap["camera"].get("angles") or snap["eye"]["ang"])
        fov = snap["camera"].get("fov") or snap["eye"].get("fov") or 75
        cam_label = "calcview camera"; source_fov = True
    elif mode == "eye":
        eye = vec_list(snap["eye"]["pos"]); ang = ang_list(snap["eye"]["ang"]); fov = snap["eye"].get("fov") or 75; cam_label = "owner eye"; source_fov = True
    else:
        pts = []
        for e in (show or ents):
            pts.append(e["p"])
        if not pts:
            pts = [[0, 0, 0]]
        cx = sum(p[0] for p in pts) / len(pts); cy = sum(p[1] for p in pts) / len(pts); cz = sum(p[2] for p in pts) / len(pts)
        rad = 40
        for e in (show or ents):
            b = e["b"]
            ext = max(abs(b[3] - b[0]), abs(b[4] - b[1]), abs(b[5] - b[2])) / 2
            rad = max(rad, math.dist(e["p"], (cx, cy, cz)) + ext)
        dist = rad * 2.2
        yaw, pitch = 35.0, 25.0
        f, _, _ = a2m(pitch, yaw, 0)
        eye = [cx - f[0] * dist, cy - f[1] * dist, cz - f[2] * dist]
        ang = [pitch, yaw, 0]; fov = 60
    f, rt, up = a2m(*ang)
    if source_fov:  # game camera: Source defines fov at 4:3 (view.cpp ScaleFOVByWidthRatio), so vertical fov is fixed
        focal = (H / 2) / (math.tan(math.radians(fov) / 2) * 0.75)
    else:
        focal = (W / 2) / math.tan(math.radians(fov) / 2)

    def proj(p):
        v = vsub(p, eye)
        z = vdot(v, f)
        if z < 1:
            return None
        return (W / 2 + vdot(v, rt) / z * focal, H / 2 - vdot(v, up) / z * focal, z)

    im = Image.new("RGBA", (W, H), (0, 0, 0, 255))
    d = ImageDraw.Draw(im, "RGBA")
    # sky / ground backdrop + grid on z=floor
    for yy in range(H):
        t = yy / H
        d.line([(0, yy), (W, yy)], fill=(int(70 + 60 * t), int(90 + 50 * t), int(120 + 30 * t), 255))
    floor = (snap.get("world") or {}).get("floor", 0)
    if floor is not False:
        gc = (eye[0] // 64 * 64, eye[1] // 64 * 64)
        for i in range(-24, 25):
            for j in range(-12, 12):
                for a, b in (((gc[0] + i * 64, gc[1] + j * 128), (gc[0] + i * 64, gc[1] + (j + 1) * 128)), ((gc[0] + j * 128, gc[1] + i * 64), (gc[0] + (j + 1) * 128, gc[1] + i * 64))):
                    pa, pb = proj((a[0], a[1], floor)), proj((b[0], b[1], floor))
                    if pa and pb:
                        d.line([pa[:2], pb[:2]], fill=(40, 50, 40, 140), width=1)
    faces = []
    boxes = [(e, e["b"]) for e in ents]
    for wb in (snap.get("world") or {}).get("boxes", []) or []:
        mn, mx = wb["min"], wb["max"]
        cxyz = [(mn[i] + mx[i]) / 2 for i in range(3)]
        boxes.append(({"p": cxyz, "a": [0, 0, 0], "c": [120, 120, 110, 255], "k": "worldbox"}, [mn[i] - cxyz[i] for i in range(3)] + [mx[i] - cxyz[i] for i in range(3)]))
    light = (0.4, 0.3, 0.86)
    for e, b in boxes:
        bf, br, bu = a2m(*e["a"])
        bl = (-br[0], -br[1], -br[2])
        p = e["p"]

        def corner(x, y, z):
            return (p[0] + bf[0] * x + bl[0] * y + bu[0] * z, p[1] + bf[1] * x + bl[1] * y + bu[1] * z, p[2] + bf[2] * x + bl[2] * y + bu[2] * z)
        x1, y1, z1, x2, y2, z2 = b
        C = [corner(x, y, z) for x in (x1, x2) for y in (y1, y2) for z in (z1, z2)]
        quads = [((0, 1, 3, 2), (-1, 0, 0)), ((4, 5, 7, 6), (1, 0, 0)), ((0, 1, 5, 4), (0, -1, 0)), ((2, 3, 7, 6), (0, 1, 0)), ((0, 2, 6, 4), (0, 0, -1)), ((1, 3, 7, 5), (0, 0, 1))]
        base = e["c"]
        if e["k"] == "player":
            base = [150, 150, 160, 255]
        elif e["k"] == "chip":
            base = [40, 40, 40, 255]
        for idx, n in quads:
            nw = tuple(bf[i] * n[0] + bl[i] * n[1] + bu[i] * n[2] for i in range(3))
            ctr = tuple(sum(C[k][i] for k in idx) / 4 for i in range(3))
            if vdot(nw, vsub(eye, ctr)) <= 0:
                continue
            P = [proj(C[k]) for k in idx]
            if any(q is None for q in P):
                continue
            sh = 0.45 + 0.55 * max(0, vdot(nw, light))
            fc = (int(base[0] * sh), int(base[1] * sh), int(base[2] * sh), int(base[3]))
            faces.append((sum(q[2] for q in P) / 4, [q[:2] for q in P], fc, id(e)))
    # sphere models: replace their box faces with a shaded disc
    spheres = []
    for e, b in boxes:
        if "sphere" in str(e.get("model", "")).lower():
            q = proj(e["p"])
            if q:
                rad = max(abs(b[3] - b[0]), abs(b[4] - b[1]), abs(b[5] - b[2])) / 2
                spheres.append((q[2], q[0], q[1], rad / q[2] * focal, e["c"], id(e)))
    sphere_ids = {s[5] for s in spheres}
    items = [(z, "f", pts, fc) for z, pts, fc, *rest in [(f[0], f[1], f[2], f[3] if len(f) > 3 else None) for f in faces] if not (rest and rest[0] in sphere_ids)]
    items += [(z, "s", (x, y, r), c) for z, x, y, r, c, _ in spheres]
    items.sort(key=lambda t: -t[0])
    for _, kind, geo, fc in items:
        if kind == "f":
            d.polygon(geo, fill=fc, outline=(0, 0, 0, 90))
        else:
            x, y, r = geo
            c = tuple(int(v) for v in fc[:4])
            d.ellipse([x - r, y - r, x + r, y + r], fill=(int(c[0] * .6), int(c[1] * .6), int(c[2] * .6), c[3]), outline=(0, 0, 0, 90))
            d.ellipse([x - r * .75, y - r * .85, x + r * .55, y + r * .45], fill=c)
    for e in ents:
        if e["k"] == "player" and e.get("name"):
            q = proj((e["p"][0], e["p"][1], e["p"][2] + 80))
            if q:
                d.text((q[0] - 20, q[1]), e["name"], fill=(255, 255, 255, 230), font=font(12))
    d.text((6, H - 18), f"3D {cam_label} (holograms as boxes)", fill=(255, 255, 255, 200), font=font(11))
    return im


# ----------------------------------------------------------------------------------------- HUD backdrop / cropping
_bd = {}


def hud_backdrop(W, H):
    if (W, H) in _bd:
        return _bd[(W, H)].copy()
    im = Image.new("RGBA", (W, H))
    d = ImageDraw.Draw(im)
    for y in range(H):
        t = y / H
        c = (int(95 + 40 * t), int(115 + 25 * t), int(140 - 20 * t)) if t < 0.55 else (int(70 - 20 * (t - .55)), int(78 - 20 * (t - .55)), int(62 - 20 * (t - .55)))
        d.line([(0, y), (W, y)], fill=c + (255,))
    _bd[(W, H)] = im
    return im.copy()


def content_bbox(layer, pad=24):
    bb = layer.getchannel("A").getbbox()
    if not bb:
        return None
    x0, y0, x1, y1 = bb
    W, H = layer.size
    return (max(0, x0 - pad), max(0, y0 - pad), min(W, x1 + pad), min(H, y1 + pad))


def frame_tiles(frame, world=None, view="auto"):
    """-> list of (label, Image)"""
    rast = Raster(frame["surfaces"])
    tiles = []
    for name in sorted(frame["surfaces"], key=lambda n: (n.startswith("rt:"), n)):
        s = frame["surfaces"][name]
        if name.startswith("rt:"):
            im = rast.surface(name)
            if im is None or not im.getchannel("A").getbbox():
                continue
            bg = Image.new("RGBA", im.size, (30, 30, 30, 255))
            bg.alpha_composite(im)
            tiles.append((f"{name} (render target)", bg.resize((384, 384))))
        elif name == "hud":
            layer = rast.surface("hud")
            bb = content_bbox(layer)
            full = hud_backdrop(*layer.size)
            full.alpha_composite(layer)
            if bb:
                crop = full.crop(bb)
                note = f"hud crop {bb[0]},{bb[1]}-{bb[2]},{bb[3]} of {layer.size[0]}x{layer.size[1]}"
            else:
                crop = full.resize((480, 270))
                note = "hud (nothing drawn)"
            tiles.append((note, crop))
        else:
            im = rast.surface(name)
            bg = Image.new("RGBA", im.size, (0, 0, 0, 255))
            bg.alpha_composite(im)
            tiles.append((f"{name} {im.size[0]}x{im.size[1]}", bg))
    if world is not None and view != "none":
        if world.get("camera") and view in ("auto", "camera"):
            tiles.append(("", render_world(world, mode="camera")))
        if view == "eye" and world.get("eye"):
            tiles.append(("", render_world(world, mode="eye")))
        if any(e["k"] in ("holo", "holo_cl", "prop") for e in world.get("ents", [])):
            tiles.append(("", render_world(world, mode="overview")))
    return tiles


def sheet(tiles, path, cols=None, maxw=1600, title=None):
    if not tiles:
        return None
    # scale tiles to max 640 wide
    prepped = []
    for label, im in tiles:
        im = im.convert("RGBA")
        if im.width > 640 or im.height > 640:
            r = min(640 / im.width, 640 / im.height)
            im = im.resize((max(1, int(im.width * r)), max(1, int(im.height * r))))
        prepped.append((label, im))
    cols = cols or min(len(prepped), max(1, maxw // max(im.width for _, im in prepped)))
    rows = [prepped[i:i + cols] for i in range(0, len(prepped), cols)]
    lab = 30
    top = 26 if title else 0
    W = min(maxw, sum(max((im.width for _, im in prepped), default=1) for _ in range(cols)) + 8 * (cols + 1))
    cw = (W - 8 * (cols + 1)) // cols
    heights = [max(int(im.height * min(1, cw / im.width)) for _, im in r) + lab for r in rows]
    H = top + sum(heights) + 8 * (len(rows) + 1)
    out = Image.new("RGBA", (W, H), (24, 24, 28, 255))
    d = ImageDraw.Draw(out)
    if title:
        d.text((8, 6), title, fill=(255, 255, 255, 255), font=font(14, True))
    y = top + 8
    for r, h in zip(rows, heights):
        x = 8
        for label, im in r:
            sc = min(1, cw / im.width)
            ti = im.resize((max(1, int(im.width * sc)), max(1, int(im.height * sc)))) if sc < 1 else im
            out.alpha_composite(ti, (x, y + lab))
            for li, line in enumerate(label.split("\n")[:2]):
                d.text((x, y + 1 + li * 14), line[: max(10, cw // 7)], fill=(230, 230, 230, 255), font=font(12))
            x += cw + 8
        y += h + 8
    out.convert("RGB").save(path)
    return path


def render_report(rep, outdir, view="auto"):
    frames = rep.get("frames", [])
    worlds = rep.get("worldFrames") or []
    tiles = []
    for i, fr in enumerate(frames):
        w = worlds[min(i, len(worlds) - 1)] if worlds else rep.get("world")
        for label, im in frame_tiles(fr, w if fr["inst"].endswith("Owner") or len(frames) == 1 else None, view):
            tiles.append((f"t={fr['t']} {fr['inst']} {label}".strip(), im))
            os.makedirs(os.path.join(outdir, "frames"), exist_ok=True)
            im.convert("RGB").save(os.path.join(outdir, "frames", f"f{i:02d}_{len(tiles):02d}.png"))
    if not frames and rep.get("world") and view != "none":
        tiles.append(("final world", render_world(rep["world"])))
    return sheet(tiles, os.path.join(outdir, "sheet.png"), title=f"sfsim: {rep.get('stats', {}).get('chip')}")


def render_variants(pairs, outdir, surface=None, view="auto"):
    tiles = []
    for r, rep in pairs:
        lbl = " ".join(f"{k}={v}" for k, v in (r.get("cfg") or {}).items())
        sc = r.get("score")
        head = (f"score={sc:.4g} " if isinstance(sc, (int, float)) else "") + (f"ERR " if r.get("errors") else "")
        frames = rep.get("frames", [])
        world = (rep.get("worldFrames") or [rep.get("world")])[-1]
        fr = frames[-1] if frames else None
        chosen = None
        if fr:
            ts = frame_tiles(fr, world, view)
            if surface:
                want = {"hud": "hud", "screen": "screen", "world": "3D"}.get(surface, surface)
                ts2 = [t for t in ts if t[0].startswith(want) or (want == "3D" and t[0] == "")]
                ts = ts2 or ts
            chosen = ts[0][1] if ts else None
        if chosen is None and world:
            chosen = render_world(world)
        if chosen is not None:
            tiles.append((head + "\n" + lbl, chosen))
    return sheet(tiles, os.path.join(outdir, "variants_sheet.png"), title=f"sfsim variants ({len(tiles)})")
