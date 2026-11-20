#!/usr/bin/env python3
"""SFSynth analyzer: turns an audio sample into a StarfallEx patch file for sfsynth.

  python sfsynth_analyze.py input.(wav|mp3|ogg|...) --name kick [--partials 40] [--bands 16]
                            [--rate 22050] [--pcm] [--out patches/] [--compare cmp.wav]

Resynth mode (default): sinusoidal partial tracking + band-passed noise for the residual.
PCM mode (--pcm): the sample itself, 8-bit mu-law, base64 (exact up to mu-law/rate loss).

The renderer here mirrors sfsynth/core.txt (same block size, envelopes, filters and RNG),
so the match score printed is what the chip will produce.
"""
import argparse, base64, os, re, subprocess, sys
import numpy as np
from scipy.signal import lfilter

BLOCK = 32
TAU = 2 * np.pi

# ---------------------------------------------------------------- io
def load_audio(path, sr):
    cmd = ["ffmpeg", "-v", "error", "-i", path, "-ac", "1", "-ar", str(sr), "-f", "f32le", "-"]
    raw = subprocess.run(cmd, capture_output=True, check=True).stdout
    return np.frombuffer(raw, dtype=np.float32).astype(np.float64)

def write_wav(path, x, sr):
    import wave
    x = np.clip(np.round(x * 32767), -32768, 32767).astype("<i2")
    with wave.open(path, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(sr); w.writeframes(x.tobytes())

def trim(x, sr, floor_db=-50.0, max_len=4.0):
    peak = np.max(np.abs(x)) or 1.0
    thr = peak * 10 ** (floor_db / 20)
    idx = np.where(np.abs(x) > thr)[0]
    if len(idx) == 0:
        return x[:1]
    a = max(0, idx[0] - int(0.002 * sr))
    b = min(len(x), idx[-1] + int(0.02 * sr))
    x = x[a:b]
    return x[: int(max_len * sr)]

# ---------------------------------------------------------------- renderer (mirror of core.txt)
def env_eval(bp, t):
    ts, vs = np.asarray(bp[0::2], float), np.asarray(bp[1::2], float)
    return np.interp(t, ts, vs)

def bpf(fc, q, sr):
    w0 = TAU * fc / sr
    alpha = np.sin(w0) / (2 * q)
    a0 = 1 + alpha
    return np.array([alpha / a0, 0.0, -alpha / a0]), np.array([1.0, -2 * np.cos(w0) / a0, (1 - alpha) / a0])

def park_miller(n, seed):
    out = np.empty(n)
    s = seed
    for i in range(n):
        s = (s * 16807) % 2147483647
        out[i] = s / 1073741823.5 - 1
    return out, s

def ramp_amp(bp, N, sr):
    """Per-sample amplitude exactly as core.txt builds it: linear per block between env values."""
    nblk = (N + BLOCK - 1) // BLOCK
    starts = np.arange(nblk + 1) * BLOCK
    ev = env_eval(bp, starts / sr)
    j = np.arange(N)
    blk = j // BLOCK
    frac = (j % BLOCK) / BLOCK
    return ev[blk] + (ev[blk + 1] - ev[blk]) * frac, blk, starts

def render_partials(parts, N, sr):
    out = np.zeros(N)
    for pt in parts:
        amp, blk, starts = ramp_amp(pt["a"], N, sr)
        fblk = env_eval(pt["f"], starts[:-1] / sr)
        dead = fblk >= sr * 0.5
        inc = TAU * fblk[blk] / sr
        ph = pt.get("p", 0.0) + np.concatenate(([0.0], np.cumsum(inc)[:-1]))
        a = np.where(dead[blk], 0.0, amp)
        out += a * np.sin(ph)
    return out

def unit_band(n, sr, lo, hi):
    """Filtered white noise for one band (2 cascaded RBJ band-passes)."""
    fc = np.sqrt(lo * hi); q = fc / (hi - lo)
    b, a = bpf(fc, q, sr)
    return b, a

def render_noise(bands, N, sr, seed=12345):
    if not bands:
        return np.zeros(N)
    wn, _ = park_miller(N, seed)
    out = np.zeros(N)
    for bd in bands:
        b, a = unit_band(N, sr, bd["lo"], bd["hi"])
        y = lfilter(b, a, lfilter(b, a, wn))
        amp, _, _ = ramp_amp(bd["a"], N, sr)
        out += amp * y
    return out

def render(patch):
    sr = patch["rate"]; N = int(np.floor(patch["len"] * sr + 0.5))
    if patch["mode"] == "pcm":
        return mulaw_decode(base64.b64decode(patch["pcm"]))
    return render_partials(patch["partials"], N, sr) + render_noise(patch["noise"], N, sr, patch.get("seed", 12345))

# ---------------------------------------------------------------- mu-law (matches core.txt table)
def mulaw_table():
    t = np.zeros(256)
    for b in range(256):
        u = 255 - b
        sign = -1 if u >= 128 else 1
        u %= 128
        e, m = u // 16, u % 16
        t[b] = sign * (((m * 8 + 132) * 2 ** e) - 132) / 32124
    return t
MU = mulaw_table()

def mulaw_encode(x):
    # nearest-entry encode against the exact decode table
    order = np.argsort(MU); sv = MU[order]
    idx = np.clip(np.searchsorted(sv, x), 1, 255)
    left, right = sv[idx - 1], sv[idx]
    pick = np.where(np.abs(x - left) <= np.abs(x - right), idx - 1, idx)
    return order[pick].astype(np.uint8)

def mulaw_decode(bts):
    return MU[np.frombuffer(bts, dtype=np.uint8)]

# ---------------------------------------------------------------- analysis
def stft(x, win, hop, nfft):
    w = np.hanning(win)
    pad = np.concatenate((np.zeros(win // 2), x, np.zeros(win)))
    nfr = 1 + (len(x)) // hop
    frames = np.stack([pad[i * hop: i * hop + win] * w for i in range(nfr)])
    return np.fft.rfft(frames, nfft, axis=1), w

def pick_peaks(mag_db, floor_db, maxpk):
    m = mag_db
    c = (m[1:-1] > m[:-2]) & (m[1:-1] >= m[2:]) & (m[1:-1] > floor_db)
    idx = np.where(c)[0] + 1
    if len(idx) > maxpk:
        idx = idx[np.argsort(m[idx])[::-1][:maxpk]]
    a, b, cc = m[idx - 1], m[idx], m[idx + 1]
    den = a - 2 * b + cc
    off = np.where(den != 0, 0.5 * (a - cc) / np.where(den == 0, 1, den), 0)
    peak_db = b - 0.25 * (a - cc) * off
    return idx + off, peak_db

def track_partials(x, sr, win, hop, nfft, floor_db, max_tracks):
    X, w = stft(x, win, hop, nfft)
    norm = 2.0 / np.sum(w)
    mag = np.abs(X) * norm
    mdb = 20 * np.log10(mag + 1e-12)
    gmax = mdb.max()
    tracks, active = [], []   # track: dict(fr=[], f=[], a=[])
    for fi in range(mdb.shape[0]):
        frame_floor = max(gmax + floor_db, mdb[fi].max() - 60)
        bins, pdb = pick_peaks(mdb[fi], frame_floor, 80)
        freqs = bins * sr / nfft
        amps = 10 ** (pdb / 20)
        order = np.argsort(amps)[::-1]
        used = set(); new_active = []
        for t in sorted(active, key=lambda t: -t["a"][-1]):
            best, bd = None, None
            pred = t["f"][-1]
            if len(t["f"]) >= 2 and t["fr"][-1] - t["fr"][-2] == 1:
                pred = max(20.0, 2 * t["f"][-1] - t["f"][-2])   # follow glides/chirps
            for k in order:
                if k in used: continue
                df = abs(freqs[k] - pred)
                if df < max(0.05 * pred, 2 * sr / nfft) and (bd is None or df < bd):
                    best, bd = k, df
            if best is not None:
                used.add(best)
                t["fr"].append(fi); t["f"].append(freqs[best]); t["a"].append(amps[best]); t["miss"] = 0
                new_active.append(t)
            else:
                t["miss"] = t.get("miss", 0) + 1
                if t["miss"] <= 1: new_active.append(t)
        for k in order:
            if k in used or freqs[k] < 20 or freqs[k] > sr * 0.47: continue
            t = {"fr": [fi], "f": [freqs[k]], "a": [amps[k]], "miss": 0}
            tracks.append(t); new_active.append(t)
        active = new_active
    tracks = [t for t in tracks if len(t["fr"]) >= 3]
    for t in tracks:
        t["energy"] = float(np.sum(np.square(t["a"])))
    tracks.sort(key=lambda t: -t["energy"])
    return tracks[:max_tracks * 3]

def rdp(ts, vs, tol):
    ts, vs = np.asarray(ts, float), np.asarray(vs, float)
    keep = np.zeros(len(ts), bool); keep[0] = keep[-1] = True
    stack = [(0, len(ts) - 1)]
    while stack:
        i, j = stack.pop()
        if j <= i + 1: continue
        t0, t1, v0, v1 = ts[i], ts[j], vs[i], vs[j]
        interp = v0 + (v1 - v0) * (ts[i + 1:j] - t0) / (t1 - t0)
        err = np.abs(vs[i + 1:j] - interp)
        k = int(np.argmax(err))
        if err[k] > tol:
            m = i + 1 + k; keep[m] = True
            stack += [(i, m), (m, j)]
    return ts[keep], vs[keep]

def chain_tracks(tracks, max_parts, hop, sr):
    """Pack non-overlapping tracks into partial slots (fewer oscillators, same sound)."""
    tracks = sorted(tracks, key=lambda t: -t["energy"])
    slots = []
    for t in tracks:
        s0, s1 = t["fr"][0], t["fr"][-1]
        best = None
        for sl in slots:
            if all(s1 + 2 < o["fr"][0] or s0 > o["fr"][-1] + 2 for o in sl):
                fm = np.mean(t["f"]); dist = min(abs(np.log2(fm / np.mean(o["f"]))) for o in sl)
                if best is None or dist < best[0]: best = (dist, sl)
        if best is not None and best[0] < 0.5:
            best[1].append(t)
        elif len(slots) < max_parts:
            slots.append([t])
    return [sorted(sl, key=lambda t: t["fr"][0]) for sl in slots]

def slot_to_partial(slot, hop, sr, amp_tol, cents_tol):
    T, F, A = [], [], []
    dt = hop / sr
    for t in slot:
        tt = np.array(t["fr"]) * dt
        T += [tt[0] - dt]; F += [t["f"][0]]; A += [0.0]
        T += list(tt); F += list(t["f"]); A += list(t["a"])
        T += [tt[-1] + dt]; F += [t["f"][-1]]; A += [0.0]
    T = np.maximum(np.array(T), 0.0); F = np.array(F); A = np.array(A)
    # enforce strictly increasing times
    keep = np.concatenate(([True], np.diff(T) > 1e-6)); T, F, A = T[keep], F[keep], A[keep]
    ta, va = rdp(T, A, amp_tol * A.max())
    tf, vf = rdp(T, np.log2(F), cents_tol / 1200)
    return {"f": interleave(tf, 2 ** vf), "a": interleave(ta, va)}

def interleave(t, v):
    out = []
    for a, b in zip(t, v): out += [float(a), float(b)]
    return out

def frame_rms(y, hop):
    n = len(y) // hop + 1
    yp = np.concatenate((y, np.zeros(n * hop - len(y) + hop)))
    e = np.square(yp[: n * hop]).reshape(n, hop).mean(axis=1)
    e = np.convolve(e, [0.25, 0.5, 0.25], mode="same")
    return np.sqrt(e)

def fit_noise(resid, sr, nbands, hop, amp_tol, seed):
    N = len(resid)
    lo_f, hi_f = 40.0, sr * 0.47
    edges = np.geomspace(lo_f, hi_f, nbands + 1)
    wn, _ = park_miller(min(N, sr) if N > 2048 else 8192, seed + 999)
    bands = []
    dt = hop / sr
    for i in range(nbands):
        lo, hi = edges[i], edges[i + 1]
        b, a = unit_band(N, sr, lo, hi)
        unit = np.sqrt(np.mean(np.square(lfilter(b, a, lfilter(b, a, wn)))[256:]))
        r = frame_rms(lfilter(b, a, lfilter(b, a, resid)), hop) / max(unit, 1e-9)
        if r.max() < 1e-4: continue
        t = np.arange(len(r)) * dt + dt * 0.5
        t = np.concatenate(([0.0], t)); r = np.concatenate(([r[0]], r))
        tt, vv = rdp(t, r, amp_tol * r.max())
        bands.append({"lo": float(lo), "hi": float(hi), "a": interleave(tt, vv)})
    return bands

def spec_db(x, sr):
    X, _ = stft(x, 1024, 256, 1024)
    p = np.abs(X) ** 2
    f = np.fft.rfftfreq(1024, 1 / sr)
    edges = np.geomspace(40, sr * 0.47, 41)
    B = np.stack([p[:, (f >= edges[i]) & (f < edges[i + 1])].sum(axis=1) for i in range(40)], axis=1)
    return 10 * np.log10(B + 1e-10)

def match_score(orig, synth, sr):
    n = min(len(orig), len(synth))
    A, B = spec_db(orig[:n], sr), spec_db(synth[:n], sr)
    top = A.max()
    A, B = np.maximum(A, top - 70), np.maximum(B, top - 70)
    wts = 10 ** ((A - top) / 20)
    d = float(np.sum(np.abs(A - B) * wts) / np.sum(wts))
    wave_corr = float(np.corrcoef(orig[:n], synth[:n])[0, 1]) if n > 10 else 0.0
    return d, wave_corr

# ---------------------------------------------------------------- patch output
def fmt(v):
    s = ("%.5g" % v)
    return "0" if s in ("-0", "0") else s

def lua_list(xs):
    return "{" + ",".join(fmt(x) for x in xs) + "}"

def write_patch(patch, path):
    L = ["-- SFSynth patch, generated by sfsynth_analyze.py from: " + patch["source"],
         "return {",
         '    name = "%s", mode = "%s", rate = %d, len = %s, gain = %s, base = %s, seed = %d,'
         % (patch["name"], patch["mode"], patch["rate"], fmt(patch["len"]), fmt(patch["gain"]),
            fmt(patch.get("base", 0)), patch.get("seed", 12345))]
    if patch["mode"] == "pcm":
        L.append('    pcm = "%s",' % patch["pcm"])
    else:
        L.append("    partials = {")
        for p in patch["partials"]:
            L.append("        {f=%s, a=%s}," % (lua_list(p["f"]), lua_list(p["a"])))
        L.append("    },")
        L.append("    noise = {")
        for b in patch["noise"]:
            L.append("        {lo=%s, hi=%s, a=%s}," % (fmt(b["lo"]), fmt(b["hi"]), lua_list(b["a"])))
        L.append("    },")
    L.append("}")
    with open(path, "w") as fh:
        fh.write("\n".join(L) + "\n")

# ---------------------------------------------------------------- main
def estimate_f0(parts):
    """Lowest partial holding >=25% of the strongest partial's energy (rough note pitch)."""
    cand = []
    for p in parts:
        t = np.array(p["a"][0::2]); a = np.array(p["a"][1::2]); f = np.array(p["f"][1::2])
        e = float(np.sum(a[:-1] ** 2 * np.diff(t))) if len(t) > 1 else 0.0
        cand.append((e, float(np.median(f))))
    if not cand: return 0.0
    emax = max(c[0] for c in cand)
    return min(f for e, f in cand if e >= 0.25 * emax)

def analyze(args):
    sr = args.rate
    x = trim(load_audio(args.input, sr), sr, max_len=args.max_len)
    peak = np.max(np.abs(x)) or 1.0
    x = x / peak * 0.9
    name = re.sub(r"[^A-Za-z0-9_]", "_", args.name or os.path.splitext(os.path.basename(args.input))[0]).lower()
    base = {"name": name, "rate": sr, "len": len(x) / sr, "gain": 1.0, "seed": 12345,
            "source": os.path.basename(args.input)}
    if args.pcm:
        patch = dict(base, mode="pcm", pcm=base64.b64encode(mulaw_encode(x).tobytes()).decode())
    else:
        hop = args.hop
        N = len(x)
        wins = [args.win] if args.win else [256, 512, 1024, 2048]
        best = None
        for win in wins:
            tracks = track_partials(x, sr, win, hop, win * 4, args.floor, args.partials)
            slots = chain_tracks(tracks, args.partials, hop, sr)
            cand = [slot_to_partial(s, hop, sr, args.amp_tol, args.cents_tol) for s in slots]
            dd, _ = match_score(x, render_partials(cand, N, sr), sr)
            if len(wins) > 1: print(f"  window {win}: sines-only diff {dd:.2f} dB")
            if best is None or dd < best[0]: best = (dd, cand, win)
        allparts = best[1]
        # try fewer partials too (noisy sounds); keep the leanest patch within 0.15 dB of the best
        counts = sorted({len(allparts), len(allparts) // 2, len(allparts) // 4, 0}, reverse=True)
        results = []
        for n in counts:
            parts = allparts[:n]
            sines = render_partials(parts, N, sr) if n else np.zeros(N)
            resid = x - sines
            noise = fit_noise(resid, sr, args.bands, hop, args.amp_tol * 2, 12345) if args.bands > 0 else []
            nz = render_noise(noise, N, sr) if noise else np.zeros(N)
            ks = (0, 0.125, 0.25, 0.5, 0.75, 1.0, 1.5, 2.0, 3.0) if noise else (0,)
            if n == 0: ks = ks[1:] or (0,)
            dk = min((match_score(x, sines + k * nz, sr)[0], k) for k in ks)
            print(f"  partials={n:3d}: best noise {dk[1]:g}x -> {dk[0]:.2f} dB")
            results.append((dk[0], n, parts, noise, dk[1]))
        top = min(r[0] for r in results)
        d0, n, parts, noise, k = min((r for r in results if r[0] <= top + 0.15), key=lambda r: (r[1] + 8 * len(r[3]) * (r[4] > 0), r[0]))
        if k == 0: noise = []
        for b in noise: b["a"][1::2] = [v * k for v in b["a"][1::2]]
        patch = dict(base, mode="resynth", partials=parts, noise=noise, base=estimate_f0(parts))
    if patch["mode"] == "resynth":   # score exactly what gets written to the file
        r5 = lambda xs: [float(fmt(v)) for v in xs]
        patch["partials"] = [{"f": r5(p["f"]), "a": r5(p["a"])} for p in patch["partials"]]
        patch["noise"] = [{"lo": float(fmt(b["lo"])), "hi": float(fmt(b["hi"])), "a": r5(b["a"])} for b in patch["noise"]]
        patch["len"] = float(fmt(patch["len"]))
    y = render(patch)
    d, corr = match_score(x, y, sr)
    os.makedirs(args.out, exist_ok=True)
    path = os.path.join(args.out, name + ".txt")
    write_patch(patch, path)
    size = os.path.getsize(path)
    print(f"patch: {path}  ({size/1024:.1f} KB, mode={patch['mode']}, len={patch['len']:.3f}s @ {sr} Hz)")
    if patch["mode"] == "resynth":
        print(f"  partials={len(patch['partials'])}  noise bands={len(patch['noise'])}  base~{patch['base']:.1f} Hz")
    print(f"  match: spectral diff {d:.2f} dB (0 = identical; <3 very close, 3-6 close, >6 rough)  waveform corr {corr:.3f}")
    if args.compare:
        gap = np.zeros(int(0.4 * sr))
        write_wav(args.compare, np.concatenate((x, gap, y)), sr)
        print(f"  A/B file: {args.compare} (original, pause, chip render)")
    return patch, d

if __name__ == "__main__":
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("input"); ap.add_argument("--name")
    ap.add_argument("--out", default="patches")
    ap.add_argument("--rate", type=int, default=22050)
    ap.add_argument("--pcm", action="store_true", help="embed the sample itself (exact)")
    ap.add_argument("--partials", type=int, default=48)
    ap.add_argument("--bands", type=int, default=16)
    ap.add_argument("--win", type=int, default=0, help="analysis window (0 = try several, keep best)")
    ap.add_argument("--hop", type=int, default=128)
    ap.add_argument("--floor", type=float, default=-70.0, help="peak floor dB below global max")
    ap.add_argument("--amp-tol", type=float, default=0.02)
    ap.add_argument("--cents-tol", type=float, default=4.0)
    ap.add_argument("--max-len", type=float, default=4.0)
    ap.add_argument("--compare")
    analyze(ap.parse_args())
