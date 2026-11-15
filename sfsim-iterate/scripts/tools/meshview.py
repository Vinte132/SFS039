#!/usr/bin/env python3
"""Offline preview of meshes dumped by sfsim (SFSIM_MESHDUMP=<file>).

usage: meshview.py dump.txt out.png --view NAME [--view NAME ...] [--mesh 1,2,3] [--clipz 60] [--tex tag=image.png ...]
       views are "name:ex,ey,ez:tx,ty,tz:fov" (camera position, look-at target, horizontal fov), e.g.
       --view "lounge:-20,-60,12:150,20,0:90"
Vertices are drawn with their vertex colours (baked light), z-buffered; alpha < 250 is blended last.
--clipz drops triangles whose lowest vertex is above that height (a cutaway roof).
--tex multiplies the vertex colour by an image sampled at the vertex u, v (tiled), for meshes dumped with that tag.
"""
import sys, math, argparse
import numpy as np
from PIL import Image, ImageDraw


def load(path, keep=None):
    meshes, cur = [], None
    for line in open(path):
        if line.startswith("M "):
            parts = line.split()
            cur = {"id": int(parts[1]), "v": [], "tag": parts[3] if len(parts) > 3 else "-"}
            meshes.append(cur)
        elif cur is not None:
            cur["v"].append([float(x) for x in line.split()])
    out = []
    for m in meshes:
        if keep and m["id"] not in keep:
            continue
        a = np.array([r + [0.0] * (9 - len(r)) for r in m["v"]], dtype=np.float64)
        out.append((m["tag"], a))
    return out


TEX = {}
BG = (40, 46, 56)


def render(meshes, eye, target, fov, W, H, clipz=None):
    eye, target = np.array(eye, float), np.array(target, float)
    f = target - eye
    f /= np.linalg.norm(f)
    up = np.array([0, 0, 1.0])
    r = np.cross(f, up)
    if np.linalg.norm(r) < 1e-6:
        r = np.array([0, -1.0, 0])
    r /= np.linalg.norm(r)
    u = np.cross(r, f)
    fl = (W / 2) / math.tan(math.radians(fov) / 2)
    col = np.zeros((H, W, 3), np.float64)
    col[:] = BG
    zb = np.full((H, W), np.inf)
    later = []
    for mid, a in meshes:
        tris = a.reshape(-1, 3, 9)
        tex = TEX.get(mid)
        if clipz is not None:
            tris = tris[tris[:, :, 2].min(axis=1) < clipz]
        p = tris[:, :, :3] - eye
        cx, cy, cz = p @ r, p @ u, p @ f
        ok = (cz > 2).all(axis=1)
        tris, cx, cy, cz = tris[ok], cx[ok], cy[ok], cz[ok]
        sx = W / 2 + fl * cx / cz
        sy = H / 2 - fl * cy / cz
        for t in range(len(tris)):
            alpha = tris[t, :, 6].mean()
            item = (sx[t], sy[t], cz[t], tris[t, :, 3:6], alpha, tex, tris[t, :, 7:9])
            if alpha < 250:
                later.append(item)
            else:
                raster(col, zb, *item, W, H)
    later.sort(key=lambda it: -it[2].mean())
    for it in later:
        raster(col, zb, *it, W, H, blend=True)
    return Image.fromarray(np.clip(col, 0, 255).astype(np.uint8))


def raster(col, zb, xs, ys, zs, cs, alpha, tex, uvs, W, H, blend=False):
    x0, x1 = int(max(0, math.floor(xs.min()))), int(min(W - 1, math.ceil(xs.max())))
    y0, y1 = int(max(0, math.floor(ys.min()))), int(min(H - 1, math.ceil(ys.max())))
    if x0 > x1 or y0 > y1:
        return
    if (x1 - x0) * (y1 - y0) > W * H:
        return
    gx, gy = np.meshgrid(np.arange(x0, x1 + 1) + 0.5, np.arange(y0, y1 + 1) + 0.5)
    (ax, bx, cx), (ay, by, cy) = xs, ys
    den = (by - cy) * (ax - cx) + (cx - bx) * (ay - cy)
    if abs(den) < 1e-9:
        return
    w0 = ((by - cy) * (gx - cx) + (cx - bx) * (gy - cy)) / den
    w1 = ((cy - ay) * (gx - cx) + (ax - cx) * (gy - cy)) / den
    w2 = 1 - w0 - w1
    inside = (w0 >= 0) & (w1 >= 0) & (w2 >= 0)
    if not inside.any():
        return
    iz = w0 / zs[0] + w1 / zs[1] + w2 / zs[2]
    z = 1 / iz
    sub = zb[y0:y1 + 1, x0:x1 + 1]
    m = inside & (z < sub)
    if not m.any():
        return
    c = (w0[..., None] * cs[0] + w1[..., None] * cs[1] + w2[..., None] * cs[2])
    if tex is not None:
        # perspective-correct u, v, nearest texel, tiled
        u = (w0 * uvs[0, 0] / zs[0] + w1 * uvs[1, 0] / zs[1] + w2 * uvs[2, 0] / zs[2]) * z
        v = (w0 * uvs[0, 1] / zs[0] + w1 * uvs[1, 1] / zs[1] + w2 * uvs[2, 1] / zs[2]) * z
        th, tw = tex.shape[:2]
        tx = (np.floor((u % 1.0) * tw).astype(int)) % tw
        ty = (np.floor((v % 1.0) * th).astype(int)) % th
        c = c * tex[ty, tx] / 255.0
    region = col[y0:y1 + 1, x0:x1 + 1]
    if blend:
        a = alpha / 255.0
        region[m] = region[m] * (1 - a) + c[m] * a
    else:
        region[m] = c[m]
        sub[m] = z[m]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("dump")
    ap.add_argument("out")
    ap.add_argument("--view", action="append", required=True)
    ap.add_argument("--mesh", default="")
    ap.add_argument("--clipz", type=float, default=None)
    ap.add_argument("--size", default="800x450")
    ap.add_argument("--tex", action="append", default=[])
    ap.add_argument("--bg", default="40,46,56")
    a = ap.parse_args()
    W, H = [int(x) for x in a.size.split("x")]
    keep = set(int(x) for x in a.mesh.split(",") if x) or None
    meshes = load(a.dump, keep)
    for t in a.tex:
        tag, path = t.split("=", 1)
        TEX[tag] = np.array(Image.open(path).convert("RGB"), dtype=np.float64)
    global BG
    BG = tuple(int(x) for x in a.bg.split(","))
    imgs = []
    for v in a.view:
        name, e, t, fov = v.split(":")
        img = render(meshes, [float(x) for x in e.split(",")], [float(x) for x in t.split(",")], float(fov), W, H, a.clipz if name.startswith("top") else None)
        ImageDraw.Draw(img).text((8, 6), name, fill=(255, 255, 255))
        imgs.append(img)
    cols = 2 if len(imgs) > 1 else 1
    rows = (len(imgs) + cols - 1) // cols
    sheet = Image.new("RGB", (W * cols, H * rows), (20, 20, 24))
    for i, img in enumerate(imgs):
        sheet.paste(img, ((i % cols) * W, (i // cols) * H))
    sheet.save(a.out)
    print("wrote", a.out)


if __name__ == "__main__":
    main()
