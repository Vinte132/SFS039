#!/usr/bin/env python3
"""sfsound: one-step "sample -> StarfallEx sound" converter.

  python sfsound.py convert SAMPLE --name zap --project PROJECT_DIR [--index hl2.idx.npz]
                    [--engine auto|sndlib|mosaic] [--voices 14] [--events 32] [--reports DIR]

* Runs every available engine on the sample (sndlib synth always; mosaic when an index of game
  sounds is given), renders each result exactly as the chip would play it, scores it, and keeps the best.
* Installs PROJECT_DIR/lib/sfsound.txt (the drop-in library) and PROJECT_DIR/lib/sfsound_patches/<name>.txt.
* Writes a report: <reports>/<name>.png (spectrograms + loudness envelopes of the original vs each engine)
  and <name>_ab.wav (original, pause, chosen result).

In the project:   local SFSound = require("lib/sfsound.txt")   SFSound.play("zap", { ent = someEntity })
"""
import argparse, json, os, re, shutil, sys, warnings
import numpy as np
warnings.filterwarnings("ignore")
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import sfsynth_analyze as A
import sfsynth_sndlib as SL
import sfsynth_mosaic as MO

SR = 22050
LIB_SRC = os.path.join(HERE, "..", "..", "chips", "sfsound", "lib", "sfsound.txt")

def quiet(*_): pass

def run_sndlib(x, a, log):
    args = argparse.Namespace(voices=a.voices, noise=a.noise, hop=128, amp_tol=0.03, cents_tol=6.0)
    xs = x / np.max(np.abs(x)) * 0.9                       # sndlib analyses at 0.9 peak
    vs, nv, y, d, f0 = SL.analyze(xs, args, log=log)
    y = y * (np.max(np.abs(x)) / 0.9)
    def writer(name, path, source):
        SL.write_patch({"name": name, "len": len(x) / SR, "base": f0, "voices": vs, "noise": nv, "source": source}, path)
    return {"engine": "sndlib", "audio": y, "spec": None, "writer": writer,
            "detail": f"{len(vs)} sine voices + {len(nv)} noise layers", "sounds": len(vs) + len(nv),
            "net": "~%d pitch/volume updates per play" % (sum(len(v['t']) for v in vs) * 2 + sum(len(v['t']) for v in nv) * 2)}

def run_mosaic(x, a, log):
    idx = MO.load_index(a.index)
    heads = MO.build_heads(idx)
    tb = MO.bands(x)
    ev = MO.match(tb, idx, heads, a.events, a.concurrent, a.presel, MO_TOL, 1.0, log=log)
    for e in ev:
        e["vol"] = float(A.fmt(e["vol"])); e["t"] = float(A.fmt(e["t"])); e["stop"] = float(A.fmt(e["stop"]))
    have_audio = all(os.path.exists(os.path.join(idx["root"], "sound", e["path"])) or
                     os.path.exists(os.path.join(idx["root"], e["path"])) for e in ev)
    y, spec = None, None
    if have_audio:
        y = MO.render(ev, idx, len(x))
    else:   # index only: estimate the result in the band domain
        spec = np.zeros_like(tb)
        for e in ev:
            k = int(round(np.log(e["pitch"] / 100) / np.log(MO.BAND_RATIO)))
            at = MO.atom(idx["specs"][e["fi"]], k)
            s = int(round(e["t"] * SR / MO.HOP))
            L = at.shape[1] if not e["stop"] else int(round((e["stop"] - e["t"]) * SR / MO.HOP))
            L = max(0, min(L, at.shape[1], tb.shape[1] - s))
            spec[:, s:s + L] += e["vol"] * at[:, :L]
    def writer(name, path, source):
        MO.write_patch({"name": name, "len": len(x) / SR, "events": ev, "source": source}, path)
    return {"engine": "mosaic", "audio": y, "spec": spec, "writer": writer,
            "detail": f"{len(ev)} events from {len(set(e['path'] for e in ev))} game sounds", "sounds": a.concurrent,
            "net": f"{len(ev)} emits per play", "events": ev}

MO_TOL = 0.0005

def band_db(S):
    return 20 * np.log10(np.maximum(S, 1e-6))

def score(x, r):
    """Spectral difference in dB (lower = closer). Uses audio when available, else band spectra."""
    if r["audio"] is not None:
        return A.match_score(x, r["audio"], SR)[0], False
    a, b = MO.bands(x) ** 2, r["spec"] ** 2                 # same weighting as match_score, on 48 bands
    A_, B_ = 10 * np.log10(a + 1e-10), 10 * np.log10(b + 1e-10)
    top = A_.max(); A_, B_ = np.maximum(A_, top - 70), np.maximum(B_, top - 70)
    w = 10 ** ((A_ - top) / 20)
    return float(np.sum(np.abs(A_ - B_) * w) / np.sum(w)), True

def report(path, name, x, results, best):
    import matplotlib; matplotlib.use("Agg")
    import matplotlib.pyplot as plt
    rows = 1 + len(results)
    fig, ax = plt.subplots(rows + 1, 1, figsize=(10, 2.1 * (rows + 1)), constrained_layout=True)
    tb = MO.bands(x); top = band_db(tb).max()
    ext = [0, tb.shape[1] * MO.HOP / SR, 0, MO.NB]
    def show(i, S, title):
        ax[i].imshow(band_db(S), origin="lower", aspect="auto", extent=ext, vmin=top - 70, vmax=top, cmap="magma")
        ax[i].set_title(title, fontsize=10, loc="left")
        ticks = [0, 12, 24, 36, 47]
        ax[i].set_yticks(ticks); ax[i].set_yticklabels([f"{MO.EDGES[t]:.0f}" for t in ticks], fontsize=7)
        ax[i].set_ylabel("Hz", fontsize=8)
    show(0, tb, f"ORIGINAL  {name}  ({len(x)/SR:.2f}s)")
    env = {"original": np.sqrt(np.mean(tb ** 2, axis=0))}
    for i, r in enumerate(results, 1):
        S = MO.bands(r["audio"]) if r["audio"] is not None else r["spec"]
        S = S[:, : tb.shape[1]]
        mark = "  <- CHOSEN" if r is best else ""
        show(i, S, f"{r['engine']}: {r['score']:.2f} dB{' (est.)' if r['est'] else ''} - {r['detail']}{mark}")
        env[r["engine"]] = np.sqrt(np.mean(S ** 2, axis=0))
    t = np.arange(tb.shape[1]) * MO.HOP / SR
    for k, v in env.items():
        ax[-1].plot(t[: len(v)], 20 * np.log10(np.maximum(v, 1e-6)), label=k, lw=1.4 if k == "original" else 1)
    ax[-1].set_title("loudness envelope (dB)", fontsize=10, loc="left"); ax[-1].legend(fontsize=8)
    ax[-1].set_xlim(ext[0], ext[1]); ax[-1].set_ylim(top - 60, top + 3)
    fig.savefig(path, dpi=90); plt.close(fig)

def cmd_convert(a):
    x = A.trim(A.load_audio(a.sample, SR), SR, max_len=a.max_len)
    x = x / (np.max(np.abs(x)) or 1) * 0.85
    name = re.sub(r"[^A-Za-z0-9_]", "_", a.name or os.path.splitext(os.path.basename(a.sample))[0]).lower()
    log = print if a.verbose else quiet
    results = []
    if a.engine in ("auto", "sndlib"):
        results.append(run_sndlib(x, a, log))
    if a.engine in ("auto", "mosaic"):
        if a.index and os.path.exists(a.index): results.append(run_mosaic(x, a, log))
        elif a.engine == "mosaic": sys.exit("mosaic needs --index (a game-sound index from sfsynth_mosaic.py index)")
    for r in results: r["score"], r["est"] = score(x, r)
    best = min(results, key=lambda r: r["score"] - (a.prefer_mosaic if r["engine"] == "mosaic" else 0))

    lib_dir = os.path.join(a.project, "lib"); pdir = os.path.join(lib_dir, "sfsound_patches")
    os.makedirs(pdir, exist_ok=True)
    shutil.copyfile(a.lib or LIB_SRC, os.path.join(lib_dir, "sfsound.txt"))
    patch_path = os.path.join(pdir, name + ".txt")
    best["writer"](name, patch_path, os.path.basename(a.sample))

    os.makedirs(a.reports, exist_ok=True)
    png = os.path.join(a.reports, name + ".png"); report(png, name, x, results, best)
    ab = None
    if best["audio"] is not None:
        ab = os.path.join(a.reports, name + "_ab.wav")
        A.write_wav(ab, np.concatenate((x, np.zeros(int(0.4 * SR)), np.clip(best["audio"][: len(x)], -1, 1))), SR)
    summary = {"name": name, "chosen": best["engine"], "score_db": round(best["score"], 2), "estimated": best["est"],
               "engines": {r["engine"]: round(r["score"], 2) for r in results}, "detail": best["detail"],
               "network": best["net"], "patch": patch_path, "patch_kb": round(os.path.getsize(patch_path) / 1024, 1),
               "report": png, "ab": ab, "len_s": round(len(x) / SR, 3)}
    print(json.dumps(summary))
    return summary

if __name__ == "__main__":
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="cmd", required=True)
    c = sub.add_parser("convert")
    c.add_argument("sample"); c.add_argument("--name"); c.add_argument("--project", required=True)
    c.add_argument("--index"); c.add_argument("--engine", default="auto", choices=["auto", "sndlib", "mosaic"])
    c.add_argument("--voices", type=int, default=12, help="sndlib sine voices (leave room in the 20-sound limit)")
    c.add_argument("--noise", type=int, default=3)
    c.add_argument("--events", type=int, default=32); c.add_argument("--concurrent", type=int, default=12)
    c.add_argument("--presel", type=int, default=150)
    c.add_argument("--prefer-mosaic", type=float, default=0.5, help="dB handicap given to mosaic (lighter on network)")
    c.add_argument("--max-len", type=float, default=5.0)
    c.add_argument("--reports", default="sfsound_reports"); c.add_argument("--lib")
    c.add_argument("-v", "--verbose", action="store_true")
    a = ap.parse_args()
    cmd_convert(a)
