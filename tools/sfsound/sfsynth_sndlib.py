#!/usr/bin/env python3
"""SFSynth (sound-library engine) analyzer.

Turns an audio sample into a patch for sfsynth_sl, which plays it with GMod's stock looping synth
sounds (synth/sine*.wav + synth/white_noise.wav) driven by Sound:setPitch / Sound:setVolume fades.

  python sfsynth_sndlib.py input.wav --name zap [--voices 14] [--noise 3] [--out patches] [--compare ab.wav]

Engine model (mirrors the chip):
  * each partial voice = one looping sine file, pitch% = freq / base * 100 (whole-number pitch at each
    point, max 255), volume 0-1; pitch and volume ramp linearly between points (the engine's fade)
  * the base file per voice is the lowest base that keeps its highest pitch <= 255
    (bases 440 / 880 / 1760 by default; if your server lacks a file the chip falls back and says so)
  * each noise voice = white_noise.wav pitched down, which acts as a low-pass at cutoff ~ pitch% * 220.5 Hz
"""
import argparse, os, re, sys, warnings
warnings.filterwarnings("ignore")
import numpy as np
from scipy.signal import butter, sosfilt

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import sfsynth_analyze as A

BASES = [440.0, 880.0, 1760.0]
NOISE_NYQ = 22050.0                  # white_noise.wav assumed 44.1 kHz
CUTOFFS = [700.0, 2800.0, 11025.0]   # noise voices: low-pass cutoffs (pitch 3.2%, 12.7%, 50%)
FMIN, FMAX = 30.0, 1760 * 2.55 * 0.98

def pick_base(fmax):
    for b in BASES:
        if fmax / b * 100 <= 255: return b
    return BASES[-1]

def merge_voice(pt):
    """Partial with separate f/a envelopes -> one list of (t, f, a) points on the union of times."""
    tf, vf = np.array(pt["f"][0::2]), np.array(pt["f"][1::2])
    ta, va = np.array(pt["a"][0::2]), np.array(pt["a"][1::2])
    t = np.unique(np.concatenate((tf, ta)))
    return t, np.interp(t, tf, vf), np.interp(t, ta, va)

def quantize_pitch(f, base):
    return np.clip(np.round(f / base * 100), 1, 255) * base / 100

def render_sines(voices, N, sr):
    out = np.zeros(N)
    ts = np.arange(N) / sr
    for v in voices:
        t, f, a = np.array(v["t"]), np.array(v["f"]), np.array(v["a"])
        fq = quantize_pitch(f, pick_base(f.max()))
        fs = np.interp(ts, t, fq); am = np.interp(ts, t, a, left=0, right=0)
        out += np.minimum(am, 1) * np.sin(2 * np.pi * np.cumsum(fs) / sr)
    return out

def noise_unit(N, sr, cutoff, seed):
    rng = np.random.default_rng(seed)
    w = rng.uniform(-1, 1, N) * np.sqrt(3)          # unit-RMS white
    if cutoff < sr / 2 * 0.98:
        w = sosfilt(butter(8, cutoff / (sr / 2), output="sos"), w)
    return w

def render_noise(nvoices, N, sr):
    out = np.zeros(N); ts = np.arange(N) / sr
    for i, v in enumerate(nvoices):
        am = np.interp(ts, v["t"], v["a"], left=0, right=0)
        out += np.minimum(am, 1) * noise_unit(N, sr, v["cut"], 100 + i)
    return out

def fit_noise(resid, sr, hop, amp_tol, cutoffs):
    """Stacked low-passes: solve per-frame amplitudes from region power densities (top down)."""
    X, w = A.stft(resid, 1024, hop, 1024)
    p = np.abs(X) ** 2 / (np.sum(w ** 2) * 1024 / 2)     # ~ power per bin (scaled below)
    f = np.fft.rfftfreq(1024, 1 / sr)
    df = sr / 1024
    edges = [0.0] + [min(c, sr / 2) for c in cutoffs]
    dens = []
    for k in range(len(cutoffs)):
        m = (f >= edges[k]) & (f < edges[k + 1])
        dens.append(p[:, m].sum(axis=1) / max(edges[k + 1] - edges[k], 1) / df * df)
    dens = np.array(dens)                                  # [K, frames], power per Hz (relative)
    K = len(cutoffs); amps = np.zeros_like(dens)
    for k in reversed(range(K)):
        cut = min(cutoffs[k], sr / 2)
        upper = sum(amps[j] ** 2 / min(cutoffs[j], sr / 2) for j in range(k + 1, K))
        amps[k] = np.sqrt(np.maximum(dens[k] - upper, 0) * cut)
    out = []
    dt = hop / sr
    for k in range(K):
        a = np.convolve(amps[k], [0.25, 0.5, 0.25], mode="same")
        if a.max() < 1e-3: continue
        t = np.arange(len(a)) * dt
        tt, vv = A.rdp(t, a, amp_tol * a.max())
        out.append({"cut": cutoffs[k], "t": list(tt), "a": list(vv)})
    return out

def to_voices(parts):
    vs = []
    for pt in parts:
        t, f, a = merge_voice(pt)
        med = np.median(f[a > 0]) if np.any(a > 0) else 0.0
        if med < FMIN: continue
        a = np.where((f < FMIN) | (f > FMAX), 0.0, a)
        f = np.clip(f, FMIN, FMAX)
        if a.max() <= 0: continue
        vs.append({"t": t, "f": f, "a": a})
    return vs

def write_patch(p, path):
    fm = A.fmt
    L = ["-- SFSynth sound-library patch, from: " + p["source"], "return {",
         '    name = "%s", mode = "sndlib", len = %s, base = %s,' % (p["name"], fm(p["len"]), fm(p["base"])),
         "    -- voices: flat {t, freqHz, amp, t, freqHz, amp, ...}",
         "    voices = {"]
    for v in p["voices"]:
        flat = []
        for t, f, a in zip(v["t"], v["f"], v["a"]): flat += [t, f, a]
        L.append("        {%s}," % ",".join(fm(x) for x in flat))
    L.append("    },")
    L.append("    -- noise: white noise low-passed at cut Hz; flat {t, amp, ...}")
    L.append("    noise = {")
    for v in p["noise"]:
        flat = []
        for t, a in zip(v["t"], v["a"]): flat += [t, a]
        L.append("        {cut=%s, %s}," % (fm(v["cut"]), ",".join(fm(x) for x in flat)))
    L.append("    },")
    L.append("}")
    open(path, "w").write("\n".join(L) + "\n")

def rounded(vs, keys):
    return [{k: (v[k] if not isinstance(v[k], (list, np.ndarray)) else [float(A.fmt(x)) for x in v[k]])
             for k in v} for v in vs]

def analyze(x, args, log=print):
    """x: mono float at 22050 Hz, normalised. Returns (voices, noise, rendered audio, diff dB, f0)."""
    sr = 22050
    N = len(x)

    # sine voices: try analysis windows and voice counts, keep the best
    best = None
    for win in (256, 512, 1024, 2048):
        tracks = A.track_partials(x, sr, win, args.hop, win * 4, -60, args.voices)
        tracks = [t for t in tracks if FMIN <= np.median(t["f"]) <= FMAX]
        slots = A.chain_tracks(tracks, args.voices, args.hop, sr)
        parts = [A.slot_to_partial(s, args.hop, sr, args.amp_tol, args.cents_tol) for s in slots]
        vs = to_voices(parts)
        d, _ = A.match_score(x, render_sines(vs, N, sr), sr)
        if best is None or d < best[0]: best = (d, vs, win)
    allv = best[1]
    log(f"  best window {best[2]}: sines-only {best[0]:.2f} dB with {len(allv)} voices")

    results = []
    ncut = CUTOFFS[3 - args.noise:] if args.noise else []
    for n in sorted({len(allv), len(allv) * 2 // 3, len(allv) // 3, 0}, reverse=True):
        vs = allv[:n]
        sines = render_sines(vs, N, sr) if n else np.zeros(N)
        nv = fit_noise(x - sines, sr, args.hop, args.amp_tol * 2, ncut) if ncut else []
        nz = render_noise(nv, N, sr) if nv else np.zeros(N)
        cand = [(A.match_score(x, sines + k * nz, sr)[0], k) for k in ((0, .25, .5, .75, 1, 1.5, 2, 3, 4) if nv else (0,))]
        d, k = min(cand)
        log(f"  voices={n:2d} noise layers={len(nv)}: noise {k:g}x -> {d:.2f} dB")
        results.append((d, n, vs, nv, k))
    top = min(r[0] for r in results)
    d, n, vs, nv, k = min((r for r in results if r[0] <= top + 0.15), key=lambda r: (r[1] + 3 * len(r[3]) * (r[4] > 0), r[0]))
    nv = [] if k == 0 else [dict(v, a=[a * k for a in v["a"]]) for v in nv]

    vs = rounded(vs, None); nv = rounded(nv, None)
    y = render_sines(vs, N, sr) + render_noise(nv, N, sr)
    d, corr = A.match_score(x, y, sr)
    f0 = A.estimate_f0([{"f": list(np.ravel(np.column_stack((v["t"], v["f"])))),
                          "a": list(np.ravel(np.column_stack((v["t"], v["a"]))))} for v in vs]) if vs else 0
    return vs, nv, y, d, f0

def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("input"); ap.add_argument("--name"); ap.add_argument("--out", default="patches")
    ap.add_argument("--voices", type=int, default=14, help="sine voices (chip sound limit is usually 20)")
    ap.add_argument("--noise", type=int, default=3, choices=[0, 1, 2, 3])
    ap.add_argument("--hop", type=int, default=128)
    ap.add_argument("--amp-tol", type=float, default=0.03)
    ap.add_argument("--cents-tol", type=float, default=6.0)
    ap.add_argument("--max-len", type=float, default=6.0)
    ap.add_argument("--compare")
    args = ap.parse_args()

    sr = 22050
    x = A.trim(A.load_audio(args.input, sr), sr, max_len=args.max_len)
    x = x / (np.max(np.abs(x)) or 1) * 0.9
    N = len(x)
    name = re.sub(r"[^A-Za-z0-9_]", "_", args.name or os.path.splitext(os.path.basename(args.input))[0]).lower()
    vs, nv, y, d, f0 = analyze(x, args)
    patch = {"name": name, "len": N / sr, "base": f0, "voices": vs, "noise": nv, "source": os.path.basename(args.input)}
    os.makedirs(args.out, exist_ok=True)
    path = os.path.join(args.out, name + ".txt")
    write_patch(patch, path)
    print(f"patch: {path} ({os.path.getsize(path)/1024:.1f} KB)  sine voices={len(vs)}  noise layers={len(nv)}  sounds used={len(vs)+len(nv)}")
    print(f"  match: spectral diff {d:.2f} dB (0 = identical; <3 very close, 3-6 close, >6 rough)")
    if args.compare:
        A.write_wav(args.compare, np.concatenate((x, np.zeros(int(0.4 * sr)), np.clip(y, -1, 1))), sr)
        print(f"  A/B file: {args.compare}")

if __name__ == "__main__":
    main()
