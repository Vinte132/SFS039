#!/usr/bin/env python3
# Offline composition preview of the Amber Prairie land (not the game renderer).
# Ports the chip's land formulas exactly (hash, fbm, height, albedo, lit, haze, path,
# bush placement) and ray-marches the heightfield from eye height. Clouds and the
# shell grass are not drawn: grass is approximated by blade noise near the eye.
# usage: preview.py out.png [key=value ...]   (CFG overrides)
import sys, math
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

CFG = dict(sceneYaw=0, sunYaw=125, sunPitch=38, basinR=6000, hillDist=15000, hillH=900, hillW=7000,
           rollH=700, landSeed=3, landR=80000, landHaze=26000, grassTone=0.85, pathOn=True, pathW=34,
           pathCurve=1.0, bushes=22, bushSize=1.2, grassR=2200, moonYaw=-28, moonPitch=26, moonSize=3.2,
           pitch=1.5, fov=95, eyeZ=64, farD=12000)
for a in sys.argv[2:]:
    k, v = a.split("=")
    CFG[k] = float(v) if v.replace(".", "", 1).replace("-", "", 1).isdigit() else (v == "true")
PAL = dict(sky=[(34, 66, 148), (46, 84, 166), (78, 118, 190), (184, 204, 228), (198, 206, 214)],
           sun=(255, 244, 224), amb=(118, 138, 190), ambTop=(192, 206, 236), sunI=1.05)
PAL["haze"] = PAL["sky"][3]
P = 2147483647

def hash_(ix, iy, sd):
    h = (ix * 92821 + iy * 68917 + sd * 1013 + 1234567) % P
    h = (h * 48271) % P
    h = (h * 48271) % P
    return h / P
def vnoise(x, y, sd):
    ix, iy = np.floor(x).astype(np.int64), np.floor(y).astype(np.int64)
    fx, fy = x - ix, y - iy
    fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
    a, b = hash_(ix, iy, sd), hash_(ix + 1, iy, sd)
    c, d = hash_(ix, iy + 1, sd), hash_(ix + 1, iy + 1, sd)
    ab = a + (b - a) * fx
    return ab + (c + (d - c) * fx - ab) * fy
def fbm(x, y, sd, oct):
    s, a, f, n = 0, 0.5, 1, 0
    for o in range(1, oct + 1):
        s = s + a * vnoise(x * f, y * f, sd + o * 17); n += a; a *= 0.5; f *= 2.03
    return s / n
def smooth(f):
    f = np.clip(f, 0, 1); return f * f * (3 - 2 * f)
def height(x, y):
    r = np.sqrt(x * x + y * y)
    B = max(500, CFG["basinR"])
    w = smooth((r - B) / (B * 1.2))
    sd = int(CFG["landSeed"])
    roll = (fbm(x / 7000, y / 7000, sd, 4) - 0.42) * 2 * CFG["rollH"]
    roll = np.maximum(-0.25 * CFG["rollH"], roll) * (0.55 + 0.45 * np.minimum(1, r / 30000))
    hw = max(1000, CFG["hillW"]); dx = x - CFG["hillDist"]
    hill = CFG["hillH"] * np.exp(-(dx * dx) / (hw * hw) - (y * y) / (hw * hw * 3.2))
    return w * (roll + hill)
def pathY(x):
    k = CFG["pathCurve"]; return k * (420 * np.sin((x + 600) / 3900) + 140 * np.sin(x / 1500 + 1.1) - 260)
def pathSlope(x):
    k = CFG["pathCurve"]; return k * (420 / 3900 * np.cos((x + 600) / 3900) + 140 / 1500 * np.cos(x / 1500 + 1.1))
def pathDist(x, y):
    d = np.abs(y - pathY(x)) / np.sqrt(1 + pathSlope(x) ** 2)
    return np.where((x < -700) | (x > CFG["hillDist"] + 4200), 1e9, d)
sp, sy = math.radians(CFG["sunPitch"]), math.radians(CFG["sunYaw"])
SX, SY, SZ = math.cos(sp) * math.cos(sy), math.cos(sp) * math.sin(sy), math.sin(sp)
def albedo(x, y, h):
    t = CFG["grassTone"]; sd = int(CFG["landSeed"])
    r, g, b = 92 + 114 * t, 118 - 18 * t, 44 - 10 * t
    band = fbm(x / 1300, y / 5200, sd + 7, 3); patch = fbm(x / 4000, y / 4000, sd + 11, 2); dry = fbm(x / 5200, y / 5200, sd + 23, 2)
    k = 0.7 + 0.42 * band + 0.18 * patch + np.minimum(0.12, np.maximum(0, h) * 0.00008)
    return r * k, (g + 22 * dry) * k, b * k
def lit(r, g, b, nx, ny, nz):
    S, A, T = PAL["sun"], PAL["amb"], PAL["ambTop"]
    sl = np.maximum(0, nx * SX + ny * SY + nz * SZ) * PAL["sunI"] * 1.12
    up = 0.5 + 0.5 * nz; k = 0.42 / 255
    ar, ag, ab = [(A[i] + (T[i] - A[i]) * up) * k for i in range(3)]
    return r * (S[0] / 255 * sl + ar), g * (S[1] / 255 * sl + ag), b * (S[2] / 255 * sl + ab)
def haze(r, g, b, d):
    f = (1 - np.exp(-d / max(1000, CFG["landHaze"]))) * 0.92
    R = CFG["landR"]; f = np.maximum(f, smooth((d - R * 0.72) / (R * 0.28)))
    H = PAL["haze"]
    return [np.minimum(255, c + (H[i] - c) * f) for i, c in enumerate((r, g, b))]
def normal(x, y, e):
    hx = (height(x + e, y) - height(x - e, y)) / (2 * e); hy = (height(x, y + e) - height(x, y - e)) / (2 * e)
    nl = np.sqrt(hx * hx + hy * hy + 1); return -hx / nl, -hy / nl, 1 / nl

W, H = 720, 340
fov = math.radians(CFG["fov"]); f = (W / 2) / math.tan(fov / 2)
pitch = math.radians(CFG["pitch"])
px, py = np.meshgrid(np.arange(W) + 0.5, np.arange(H) + 0.5)
cx, cy = (px - W / 2) / f, -(py - H / 2) / f
# camera looks along +x (the avenue), y left, z up
dx = np.cos(pitch) * 1 - np.sin(pitch) * cy
dz = np.sin(pitch) * 1 + np.cos(pitch) * cy
dy = -cx
n = np.sqrt(dx * dx + dy * dy + dz * dz); dx, dy, dz = dx / n, dy / n, dz / n
img = np.zeros((H, W, 3))
# sky: the painted gradient by elevation (stops as paintSky, horizon at 0.5)
el = np.degrees(np.arcsin(np.clip(dz, -1, 1)))
v = (90 - el) / 180
stops = [(0, PAL["sky"][0]), (0.5 * 0.44, PAL["sky"][1]), (0.5 * 0.8, PAL["sky"][2]), (0.495, PAL["sky"][3]), (0.5, PAL["sky"][3])]
for i in range(3):
    xs = [s[0] for s in stops]; ys = [s[1][i] for s in stops]
    img[..., i] = np.interp(v, xs, ys)
# ground: march
ez = CFG["eyeZ"]
hit = np.zeros((H, W), bool); tt = np.full((H, W), np.inf)
ts = np.concatenate([np.geomspace(20, CFG["landR"], 420)])
prev = None
for t in ts:
    m = ~hit
    if not m.any(): break
    x, y, z = dx[m] * t, dy[m] * t, ez + dz[m] * t
    under = z <= height(x, y)
    idx = np.where(m)
    hi = (idx[0][under], idx[1][under])
    hit[hi] = True; tt[hi] = t
gi = np.where(hit)
t = tt[gi]; x, y = dx[gi] * t, dy[gi] * t
h = height(x, y); d = np.sqrt(x * x + y * y)
nx, ny, nz = normal(x, y, np.maximum(40, d * 0.01))
r, g, b = albedo(x, y, h); r, g, b = lit(r, g, b, nx, ny, nz)
# texture streaks + near grass grain (stand-ins for the RT texture and the shells)
sd = int(CFG["landSeed"])
streak = 0.8 + 0.3 * fbm(x / 34, y / 400, sd + 90, 2)
near = np.clip(1 - d / CFG["grassR"], 0, 1)
grain = 1 + near * (0.35 * (fbm(x / 6, y / 14, sd + 91, 2) - 0.5))
r, g, b = r * streak * grain, g * streak * grain, b * streak * grain
# path
pd = pathDist(x, y)
onp = pd < CFG["pathW"] * 0.5
pr, pg, pb = lit(np.full_like(r, 120.0), np.full_like(r, 84.0), np.full_like(r, 52.0), nx, ny, nz)
r, g, b = np.where(onp, pr, r), np.where(onp, pg, g), np.where(onp, pb, b)
r, g, b = haze(r, g, b, d)
img[gi[0], gi[1], 0], img[gi[0], gi[1], 1], img[gi[0], gi[1], 2] = r, g, b
im = Image.fromarray(np.clip(img, 0, 255).astype(np.uint8))
dr = ImageDraw.Draw(im, "RGBA")
# day moon (crescent, lit side toward the sun)
my, mp = math.radians(CFG["sceneYaw"] + CFG["moonYaw"]), math.radians(CFG["moonPitch"])
mvec = (math.cos(mp) * math.cos(my), math.cos(mp) * math.sin(my), math.sin(mp))
def project(vx, vy, vz):
    # inverse of the camera mapping above
    cxp = -vy
    a = math.cos(pitch) * vx + math.sin(pitch) * vz
    c = -math.sin(pitch) * vx + math.cos(pitch) * vz
    if a <= 0.01: return None
    return W / 2 + cxp / a * f, H / 2 - c / a * f, a
mpj = project(*mvec)
if mpj:
    R = f * math.tan(math.radians(CFG["moonSize"]) / 2)
    dr.ellipse((mpj[0] - R, mpj[1] - R, mpj[0] + R, mpj[1] + R), fill=(236, 241, 255, 210))
    sproj = project(SX, SY, SZ)
    ang = math.atan2(-(SZ - mvec[2]), -(SY - mvec[1]))   # rough: the shadow sits away from the sun
    off = R * 0.62
    dr.ellipse((mpj[0] - R + off * math.cos(ang), mpj[1] - R + off * math.sin(ang),
                mpj[0] + R + off * math.cos(ang), mpj[1] + R + off * math.sin(ang)), fill=tuple(int(c) for c in img[int(mpj[1]), int(mpj[0])]) + (255,))
# bushes: same placement as buildBushes (makeRNG port), drawn far to near
def makeRNG(seed):
    s = [int(math.floor(seed)) % 2147483647]
    if s[0] <= 0: s[0] += 2147483646
    def r():
        s[0] = (s[0] * 16807) % 2147483647
        return (s[0] - 1) / 2147483646
    return r
rng = makeRNG(int(CFG["landSeed"]) * 131 + 7)
maxD = min(10000, CFG["farD"] * 0.8)
bushes = []
for _ in range(int(CFG["bushes"])):
    a = rng() * 2 * math.pi; dd = 900 + rng() ** 0.8 * (maxD - 900)
    bx, by = dd * math.cos(a), dd * math.sin(a)
    if float(pathDist(np.array([bx]), np.array([by]))[0]) < 350: by += 700
    nb = 1 + int(rng() * 4)
    for _ in range(nb):
        x0, y0 = bx + (rng() - 0.5) * 380, by + (rng() - 0.5) * 240
        size = (80 + rng() * 120) * CFG["bushSize"]
        rng(); rng(); rng()          # variant, flip, rotation (as in the chip)
        bushes.append((x0, y0, size))
bushes.sort(key=lambda b: -(b[0] ** 2 + b[1] ** 2))
for x0, y0, size in bushes:
    z0 = float(height(np.array([x0]), np.array([y0]))[0])
    p0 = project(x0, y0, z0 - ez); p1 = project(x0, y0, z0 + size - ez)
    if not p0 or not p1: continue
    hgt = p0[1] - p1[1]; wid = hgt * 1.05
    dd = math.hypot(x0, y0)
    hz = (1 - math.exp(-dd / CFG["landHaze"])) * 0.92
    def mix(c): return tuple(int(c[i] + (PAL["haze"][i] - c[i]) * hz) for i in range(3))
    for k, (col, sc, oy) in enumerate([((24, 38, 22), 1.0, 0.0), ((50, 66, 32), 0.75, -0.12), ((94, 102, 52), 0.35, -0.3)]):
        for j in range(5):
            ox = (j - 2) * wid * 0.17
            rr = wid * 0.24 * sc * (1 - abs(j - 2) * 0.12)
            ccx, ccy = p0[0] + ox - wid * 0.05 * k, p0[1] - hgt * (0.42 - oy) - abs(j - 2) * -hgt * 0.06
            dr.ellipse((ccx - rr, ccy - rr * 0.9, ccx + rr, ccy + rr * 0.9), fill=mix(col) + (255,))
im = im.resize((W * 2, H * 2), Image.LANCZOS)
im.save(sys.argv[1])
print("saved", sys.argv[1])
