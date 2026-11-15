# sample every hologram shell part's surface (body frame) and report any point inside the cabin box
import math, re, sys
src = open(sys.argv[1]).read()
KX, KY, KZ = [float(v) for v in re.search(r"local KX, KY, KZ = ([\d.]+), ([\d.]+), ([\d.]+)", src).groups()]
CAB = dict(x0=-147, x1=147, y=97, z0=-47, z1=54)          # cabin box + walls
def rot(p, y, r):
    p, y, r = map(math.radians, (p, y, r))
    cp, sp, cy, sy, cr, sr = math.cos(p), math.sin(p), math.cos(y), math.sin(y), math.cos(r), math.sin(r)
    f = (cp*cy, cp*sy, -sp); rt = (-sr*sp*cy + cr*sy, -sr*sp*sy - cr*cy, -sr*cp); u = (cr*sp*cy + sr*sy, cr*sp*sy - sr*cy, cr*cp)
    return f, tuple(-v for v in rt), u
def surf(kind, sx, sy, sz, n=24):
    a, b, c = sx/2, sy/2, sz/2
    pts = []
    for i in range(n):
        for j in range(n):
            th, ph = 2*math.pi*i/n, math.pi*(j+0.5)/n - math.pi/2
            if kind == "S": pts.append((a*math.cos(ph)*math.cos(th), b*math.cos(ph)*math.sin(th), c*math.sin(ph)))
            elif kind in "Tt":
                R, rr = (0.875, 0.125) if kind == "T" else (0.975, 0.025)                                   # hq_torus: tube centre 0.875, tube radius 0.125 of outer
                k = R + rr*math.cos(2*ph)
                pts.append((a*k*math.cos(th), b*k*math.sin(th), c*math.sin(2*ph)))
            elif kind in "CK":
                zz = -c + 2*c*j/(n-1); rad = 1 if kind == "C" else (1 - j/(n-1))
                pts.append((a*rad*math.cos(th), b*rad*math.sin(th), zz))
            else:
                u, v = -1 + 2*i/(n-1), -1 + 2*j/(n-1)
                for face in range(6):
                    q = [u, v]; q.insert(face % 3, 1 if face < 3 else -1); pts.append((a*q[0], b*q[1], c*q[2]))
    return pts
def inside(w):
    return CAB["x0"] < w[0] < CAB["x1"] and abs(w[1]) < CAB["y"] and CAB["z0"] < w[2] < CAB["z1"]
body = re.search(r"local BODY = \{(.*?)\n\}", src, re.S).group(1)
parts = []
for i, m in enumerate(re.finditer(r'\{ "(\w)",([^}]*)\}', body)):
    v = [float(x) for x in m.group(2).split(",")[:9]]
    x, y, z, pa, ya, ro, sx, sy, sz = v
    if sx == sy == sz: nx, ny, nz = sx*KY, sy*KY, sz*KY
    elif pa == 90: nx, ny, nz = sx*KZ, sy*KY, sz*(KX if sz > 4 else KY)
    else: nx, ny, nz = sx*KX, sy*KY, sz*KZ
    parts.append((f"BODY{i+1} {m.group(1)} {m.group(2).strip()[:40]}", m.group(1), (x*KX, y*KY, z*KZ), (pa, ya, ro), (nx, ny, nz)))
extra = re.search(r"-- CHECKPARTS(.*?)-- /CHECKPARTS", src, re.S)
if extra:
    for line in extra.group(1).strip().splitlines():
        name, k, *vals = line.strip("- ").split()
        v = [float(x) for x in vals]; parts.append((name, k, tuple(v[0:3]), tuple(v[3:6]), tuple(v[6:9])))
bad = 0
for name, k, pos, ang, size in parts:
    f, l, u = rot(*ang)
    hits = 0
    for p in surf(k, *size):
        w = [pos[i] + f[i]*p[0] + l[i]*p[1] + u[i]*p[2] for i in range(3)]
        if inside(w): hits += 1
    if hits: bad += 1; print(f"INTRUDES {name:52s} size=({size[0]:.0f},{size[1]:.0f},{size[2]:.0f}) at ({pos[0]:.0f},{pos[1]:.0f},{pos[2]:.0f}) samples={hits}")
print(f"{len(parts)} parts checked, {bad} intrude")
