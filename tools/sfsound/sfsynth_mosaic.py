#!/usr/bin/env python3
"""SFSynth mosaic: rebuild a sample out of sounds that already ship with the game.

1) Index the game's sounds once (extract them first with vpk_sounds.py):
     python sfsynth_mosaic.py index GAMESOUNDS_DIR --out hl2.idx.npz
2) Match a sample -> patch (a timed list of stock sounds with pitch, volume and cut-off):
     python sfsynth_mosaic.py match mysound.wav --index hl2.idx.npz --name zap --out patches --compare zap_ab.wav

The chip plays each event server-side with Entity:emitSound(path, level, pitch, volume) and cuts it
with Entity:stopSound(path), so every player hears it without any permission prompt.

Matching = greedy spectral matching pursuit: each step adds the (sound, pitch, onset, length, volume)
that removes the most of what's left of the target's magnitude spectrogram (48 log bands, 11.6 ms frames).
Pitch steps are ~2 semitones (one band), from 50% to 200%. Pitch changes speed too, like in game.
"""
import argparse, os, re, sys, warnings
import numpy as np
warnings.filterwarnings("ignore")
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import sfsynth_analyze as A

SR, HOP, WIN = 22050, 256, 1024
NB, FLO, FHI = 48, 40.0, 10500.0
EDGES = np.geomspace(FLO, FHI, NB + 1)
BAND_RATIO = (FHI / FLO) ** (1 / NB)          # one band shift = this pitch ratio (~2 semitones)
KMAX = int(round(np.log(2) / np.log(BAND_RATIO)))
KS = list(range(-KMAX, KMAX + 1))              # band shifts tried (pitch 50%..200%)
MAXF = int(3.0 * SR / HOP)                     # frames kept per indexed sound (first 3 s)
CUTS = [None, 0.5, 0.25, 0.12]                 # optional early stops (seconds)

_freqs = np.fft.rfftfreq(WIN, 1 / SR)
_bandmask = [(_freqs >= EDGES[b]) & (_freqs < EDGES[b + 1]) for b in range(NB)]
def bands(x):
    """Magnitude per log band per frame -> [NB, T]."""
    X, w = A.stft(x, WIN, HOP, WIN)
    P = np.abs(X) ** 2 / np.sum(w ** 2)
    out = np.stack([np.sqrt(P[:, m].sum(axis=1)) if m.any() else np.zeros(P.shape[0]) for m in _bandmask])
    return out.astype(np.float32)

# ------------------------------------------------------------------ index
def cmd_index(a):
    paths, specs, durs = [], [], []
    root = a.dir.rstrip("/\\")
    files = []
    for dp, _, fs in os.walk(root):
        for fn in fs:
            if fn.lower().endswith((".wav", ".mp3", ".ogg")): files.append(os.path.join(dp, fn))
    files.sort()
    for i, fp in enumerate(files):
        rel = os.path.relpath(fp, root).replace("\\", "/")
        gp = rel[6:] if rel.startswith("sound/") else rel        # game path as the chip uses it
        try:
            x = A.load_audio(fp, SR)
        except Exception as e:
            print("  skip", gp, e); continue
        if len(x) < HOP * 4 or np.max(np.abs(x)) < 1e-4: continue
        S = bands(x[: MAXF * HOP])
        paths.append(gp); specs.append(S); durs.append(len(x) / SR)
        if (i + 1) % 500 == 0: print(f"  {i+1}/{len(files)}")
    offs = np.cumsum([0] + [s.shape[1] for s in specs])
    np.savez_compressed(a.out, paths=np.array(paths), durs=np.array(durs),
                        offs=offs, spec=np.concatenate(specs, axis=1).astype(np.float16), root=os.path.abspath(root))
    print(f"indexed {len(paths)} sounds -> {a.out}")

def load_index(p):
    z = np.load(p, allow_pickle=False)
    spec = z["spec"].astype(np.float32); offs = z["offs"]
    return {"paths": list(z["paths"]), "durs": z["durs"], "root": str(z["root"]),
            "specs": [spec[:, offs[i]:offs[i + 1]] for i in range(len(offs) - 1)]}

# ------------------------------------------------------------------ atoms
def atom(S, k):
    """Spectrogram of sound S played at pitch ratio BAND_RATIO**k: shift bands by k, time-scale by 1/r."""
    r = BAND_RATIO ** k
    T = S.shape[1]
    L = max(1, int(T / r))
    src = np.minimum(np.arange(L) * r, T - 1)
    i0 = np.floor(src).astype(int); fr = src - i0; i1 = np.minimum(i0 + 1, T - 1)
    St = S[:, i0] * (1 - fr) + S[:, i1] * fr
    out = np.zeros_like(St)
    if k >= 0: out[k:] = St[: NB - k]
    else: out[: NB + k] = St[-k:]
    return out

def build_heads(idx, nhead=10):
    """Normalized mean spectrum of each atom's first frames, for fast preselection."""
    H, ids = [], []
    for i, S in enumerate(idx["specs"]):
        for k in KS:
            a = atom(S[:, : int(nhead * 2.1) + 2], k)[:, :nhead]
            v = a.mean(axis=1)
            n = np.linalg.norm(v)
            if n > 0: H.append(v / n); ids.append((i, k))
    return np.array(H, dtype=np.float32), ids

# ------------------------------------------------------------------ matching pursuit
def match(target, idx, heads, max_events, max_conc, presel, tol, comp=1.0, log=print):
    """Spectra are compared as magnitude**comp (comp<1 lets quiet detail count). Gains found in that
    domain map back to volume as g**(1/comp)."""
    target = target ** comp
    R = target.copy()
    T = R.shape[1]
    E0 = float(np.sum(target ** 2))
    H, ids = heads
    occ = np.zeros(T, int)
    busy = {}                                   # path -> list of (start, end) frames
    events = []
    for step in range(max_events):
        Rp = np.maximum(R, 0)
        w = np.linalg.norm(Rp, axis=0)
        if w.max() <= 0: break
        sims = H @ (Rp / np.maximum(w, 1e-9)) * w           # [atoms, T]
        cand = np.argsort(sims.max(axis=1))[::-1][:presel]
        best = None
        for ci in cand:
            fi, k = ids[ci]
            full = atom(idx["specs"][fi], k) ** comp
            path = idx["paths"][fi]
            for cut in CUTS:
                Am = full if cut is None else full[:, : max(2, int(cut * SR / HOP))]
                if cut is not None and Am.shape[1] >= full.shape[1]: continue
                L = Am.shape[1]
                n = 1 << int(np.ceil(np.log2(T + L)))
                corr = np.fft.irfft(np.sum(np.fft.rfft(R, n) * np.conj(np.fft.rfft(Am, n)), axis=0), n)[:T]
                ce = np.cumsum(np.sum(Am ** 2, axis=0))
                E = ce[np.minimum(L, T - np.arange(T)) - 1]
                g = np.clip(corr / np.maximum(E, 1e-12), 0, 1)
                gain = 2 * g * corr - g * g * E
                # constraints: concurrency limit and no overlap with the same file (stopSound stops all copies)
                occ_c = np.convolve(occ >= max_conc, np.ones(L), mode="full")[L - 1: L - 1 + T] > 0
                gain[occ_c] = -1
                for s0, s1 in busy.get(path, []):
                    gain[max(0, s0 - L + 1): s1] = -1
                tau = int(np.argmax(gain))
                if best is None or gain[tau] > best[0]:
                    best = (gain[tau], fi, k, cut, tau, g[tau], L, Am)
        if best is None or best[0] < tol * E0: break
        gval, fi, k, cut, tau, g, L, Am = best
        span = min(L, T - tau)
        R[:, tau: tau + span] -= g * Am[:, :span]
        occ[tau: tau + span] += 1
        path = idx["paths"][fi]
        busy.setdefault(path, []).append((tau, tau + L))
        pitch = int(round(100 * BAND_RATIO ** k))
        events.append({"t": tau * HOP / SR, "path": path, "pitch": pitch, "vol": float(g) ** (1 / comp),
                       "stop": (tau + L) * HOP / SR if cut is not None else 0.0, "fi": fi})
        log(f"  +{len(events):2d} t={tau*HOP/SR:6.3f}s {path:40s} pitch {pitch:3d} vol {g:.2f}"
            f"{'' if cut is None else f' cut {cut}s'}  residual {np.sum(R**2)/E0*100:5.1f}%")
    return sorted(events, key=lambda e: e["t"])

# ------------------------------------------------------------------ preview render (needs the real files)
_cache = {}
def render(events, idx, N):
    out = np.zeros(N)
    for e in events:
        fp = os.path.join(idx["root"], "sound", e["path"])
        if not os.path.exists(fp): fp = os.path.join(idx["root"], e["path"])
        if fp not in _cache: _cache[fp] = A.load_audio(fp, SR)
        x = _cache[fp]
        r = e["pitch"] / 100
        y = np.interp(np.arange(0, len(x) - 1, r), np.arange(len(x)), x)
        if e["stop"]:
            n = int((e["stop"] - e["t"]) * SR); y = y[:n].copy()
            f = min(len(y), int(0.01 * SR)); y[len(y) - f:] *= np.linspace(1, 0, f)
        s = int(round(e["t"] * SR)); y = y[: max(0, N - s)] * e["vol"]
        out[s: s + len(y)] += y
    return out

def write_patch(p, path):
    L = ["-- SFSynth mosaic patch (stock game sounds), from: " + p["source"], "return {",
         '    name = "%s", mode = "mosaic", len = %s,' % (p["name"], A.fmt(p["len"])),
         "    -- events: {time, path, pitch%, volume, stopTime (0 = let it finish)}",
         "    events = {"]
    for e in p["events"]:
        L.append('        {%s, "%s", %d, %s, %s},' % (A.fmt(e["t"]), e["path"], e["pitch"], A.fmt(e["vol"]), A.fmt(e["stop"])))
    L += ["    },", "}"]
    open(path, "w").write("\n".join(L) + "\n")

def cmd_match(a):
    idx = load_index(a.index)
    x = A.trim(A.load_audio(a.input, SR), SR, max_len=a.max_len)
    x = x / (np.max(np.abs(x)) or 1) * 0.85
    name = re.sub(r"[^A-Za-z0-9_]", "_", a.name or os.path.splitext(os.path.basename(a.input))[0]).lower()
    print(f"target {len(x)/SR:.2f}s, library {len(idx['paths'])} sounds x {len(KS)} pitches")
    heads = build_heads(idx)
    ev = match(bands(x), idx, heads, a.events, a.concurrent, a.presel, a.tol, a.compress, log=print if a.verbose else (lambda *_: None))
    for e in ev: e["vol"] = float(A.fmt(e["vol"])); e["t"] = float(A.fmt(e["t"])); e["stop"] = float(A.fmt(e["stop"]))
    y = render(ev, idx, len(x))
    d, _ = A.match_score(x, y, SR)
    os.makedirs(a.out, exist_ok=True)
    path = os.path.join(a.out, name + ".txt")
    write_patch({"name": name, "len": len(x) / SR, "events": ev, "source": os.path.basename(a.input)}, path)
    print(f"patch: {path}  events={len(ev)}  distinct sounds={len(set(e['path'] for e in ev))}")
    print(f"  match: spectral diff {d:.2f} dB (0 = identical; <3 very close, 3-6 close, 6-10 recognisable, >10 rough)")
    if a.compare:
        A.write_wav(a.compare, np.concatenate((x, np.zeros(int(0.4 * SR)), np.clip(y, -1, 1))), SR)
        print(f"  A/B file: {a.compare}")

if __name__ == "__main__":
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="cmd", required=True)
    i = sub.add_parser("index"); i.add_argument("dir"); i.add_argument("--out", default="sounds.idx.npz")
    m = sub.add_parser("match"); m.add_argument("input"); m.add_argument("--index", required=True)
    m.add_argument("--name"); m.add_argument("--out", default="patches"); m.add_argument("--compare")
    m.add_argument("--events", type=int, default=32, help="max sound events in the patch")
    m.add_argument("--concurrent", type=int, default=12, help="max sounds playing at once")
    m.add_argument("--presel", type=int, default=150, help="candidates fully searched per step")
    m.add_argument("--tol", type=float, default=0.0005, help="stop when a step removes less than this share of energy")
    m.add_argument("--max-len", type=float, default=5.0)
    m.add_argument("--compress", type=float, default=1.0, help="spectral compression for matching (1 = plain magnitude)")
    m.add_argument("-v", "--verbose", action="store_true", help="print each chosen event")
    a = ap.parse_args()
    cmd_index(a) if a.cmd == "index" else cmd_match(a)
