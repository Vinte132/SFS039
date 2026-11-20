# Stand-in "game sound" corpus (NOT real GMod files): procedural impacts, rings, voices, tones, noise
import numpy as np, os, struct, sys, io, wave
from scipy.signal import lfilter, butter, sosfilt
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sr = 22050; rng = np.random.default_rng(7)
def wavbytes(x, rate=22050):
    x = np.clip(np.round(x / (np.abs(x).max() + 1e-9) * 0.85 * 32767), -32768, 32767).astype("<i2")
    b = io.BytesIO(); w = wave.open(b, "wb"); w.setnchannels(1); w.setsampwidth(2); w.setframerate(rate); w.writeframes(x.tobytes()); w.close()
    return b.getvalue()
def t_(d): return np.arange(int(d * sr)) / sr
files = {}
for i in range(60):   # impacts: filtered noise burst + resonances
    d = rng.uniform(0.2, 1.2); t = t_(d); fc = rng.uniform(200, 6000)
    n = sosfilt(butter(2, [fc*0.5/(sr/2), min(fc*1.5, 10000)/(sr/2)], "band", output="sos"), rng.uniform(-1, 1, len(t))) * np.exp(-t * rng.uniform(15, 60))
    for _ in range(3): n += 0.3 * np.sin(2*np.pi*rng.uniform(80, 900)*t) * np.exp(-t * rng.uniform(5, 30))
    files[f"sound/physics/impact/hit{i:02d}.wav"] = n
for i in range(50):   # metal rings: inharmonic
    d = rng.uniform(0.8, 2.5); t = t_(d); f0 = rng.uniform(150, 1500); x = np.zeros_like(t)
    for r in [1, 2.4, 3.9, 5.6, 7.3]: x += rng.uniform(0.2, 1) * np.sin(2*np.pi*f0*r*t) * np.exp(-t * rng.uniform(1, 6))
    files[f"sound/physics/metal/ring{i:02d}.wav"] = x
F = {"a": (800, 1200, 2500), "e": (400, 2000, 2600), "i": (300, 2300, 3000), "o": (500, 900, 2400), "u": (350, 800, 2300)}
for i in range(80):   # voice-like buzz: pulse train through formants, gliding pitch
    d = rng.uniform(0.3, 1.5); t = t_(d); v = list(F)[i % 5]; f0 = rng.uniform(90, 220) * np.linspace(1, rng.uniform(0.8, 1.2), len(t))
    ph = np.cumsum(f0) / sr; src = (np.diff(np.floor(ph), prepend=0) > 0).astype(float)
    y = np.zeros_like(t)
    for fm in F[v]:
        r = np.exp(-np.pi * 90 / sr); th = 2 * np.pi * fm / sr
        y += lfilter([1], [1, -2*r*np.cos(th), r*r], src)
    env = np.minimum(1, t / 0.03) * np.minimum(1, (d - t) / 0.08)
    files[f"sound/vo/fake_voice/line_{v}{i:02d}.wav"] = y * env
for i in range(60):   # sweeps / zaps
    d = rng.uniform(0.2, 1.0); t = t_(d); f1, f2 = rng.uniform(100, 4000, 2)
    f = f1 * (f2 / f1) ** (t / d); ph = 2*np.pi*np.cumsum(f)/sr
    w = [np.sin(ph), np.sign(np.sin(ph)), 2*((ph/(2*np.pi)) % 1) - 1][i % 3]
    files[f"sound/weapons/fake/zap{i:02d}.wav"] = w * np.exp(-t * rng.uniform(1, 8))
for i in range(60):   # sustained tones (buttons/beeps)
    d = rng.uniform(0.15, 1.5); t = t_(d); f = rng.uniform(100, 2000); ph = 2*np.pi*f*t
    w = [np.sin(ph), np.sign(np.sin(ph)), 2*((f*t) % 1) - 1, 2*np.abs(2*((f*t) % 1) - 1) - 1][i % 4]
    files[f"sound/buttons/fake/beep{i:02d}.wav"] = w * np.minimum(1, (d - t) / 0.02) * np.minimum(1, t / 0.005)
for i in range(60):   # noise textures
    d = rng.uniform(0.3, 2.0); t = t_(d); lo = rng.uniform(50, 3000); hi = min(lo * rng.uniform(1.5, 8), 10500)
    n = sosfilt(butter(3, [lo/(sr/2), hi/(sr/2)], "band", output="sos"), rng.uniform(-1, 1, len(t)))
    files[f"sound/ambient/fake/noise{i:02d}.wav"] = n * np.sin(np.pi * t / d) ** rng.uniform(0.2, 2)
for i in range(30):   # low thumps
    d = rng.uniform(0.2, 0.8); t = t_(d); f = rng.uniform(40, 120) + rng.uniform(50, 250) * np.exp(-t * rng.uniform(15, 50))
    files[f"sound/physics/body/thump{i:02d}.wav"] = np.sin(2*np.pi*np.cumsum(f)/sr) * np.exp(-t * rng.uniform(4, 12))
# pack into a VPK v1 (dir tree + archive _000) to exercise the extractor
blobs = {k: wavbytes(v) for k, v in files.items()}
tree = io.BytesIO(); arch = io.BytesIO()
by_ext = {}
for gp in blobs:
    d, fn = gp.rsplit("/", 1); name, ext = fn.rsplit(".", 1)
    by_ext.setdefault(ext, {}).setdefault(d, []).append((name, gp))
for ext, dirs in by_ext.items():
    tree.write(ext.encode() + b"\0")
    for d, items in dirs.items():
        tree.write(d.encode() + b"\0")
        for name, gp in items:
            data = blobs[gp]; off = arch.tell(); arch.write(data)
            tree.write(name.encode() + b"\0" + struct.pack("<IHHIIH", 0, 0, 0, off, len(data), 0xFFFF))
        tree.write(b"\0")
    tree.write(b"\0")
tree.write(b"\0")
os.makedirs("fakegame", exist_ok=True)
open("fakegame/fake_sound_dir.vpk", "wb").write(struct.pack("<III", 0x55AA1234, 1, len(tree.getvalue())) + tree.getvalue())
open("fakegame/fake_sound_000.vpk", "wb").write(arch.getvalue())
print(len(files), "stand-in files packed")
