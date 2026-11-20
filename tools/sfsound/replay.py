import json, os, sys, re, numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import sfsynth_analyze as A, sfsynth_sndlib as SL
sr = 22050
def replay(log, start, dur):
    cmds = {}
    for line in log.split("\n"):
        t, vid, kind, val, fade, path = line.split()
        cmds.setdefault(int(vid), {"path": path, "P": [], "V": []})[kind].append((float(t) - start, float(val), float(fade)))
    N = int(dur * sr); ts = np.arange(N) / sr; out = np.zeros(N)
    for vid, c in cmds.items():
        def curve(lst, init):
            # piecewise-linear: each command ramps from the current value to target over fade
            pts_t, pts_v = [0.0], [init]
            for t, v, f in lst:
                cur = np.interp(t + 2e-6, pts_t, pts_v)
                # drop any points scheduled after t (a new command overrides an unfinished ramp)
                keep = [i for i, x in enumerate(pts_t) if x <= t + 2e-6]
                pts_t = [pts_t[i] for i in keep] + [t]; pts_v = [pts_v[i] for i in keep] + [cur]
                pts_t.append(t + max(f, 1e-6)); pts_v.append(v)
            return np.interp(ts, pts_t, pts_v)
        p = curve(c["P"], 100.0); v = curve(c["V"], 0.0)
        m = re.search(r"sine_(\d+)", c["path"])
        if m:
            base = float(m.group(1)); out += v * np.sin(2 * np.pi * np.cumsum(p * base / 100) / sr)
        else:  # white noise pitched: low-pass at p% of 11025*2/... (44.1k file => p*220.5 Hz)
            cut = float(np.median(p[v > 0])) * 220.5 if np.any(v > 0) else 1000
            out += v * SL.noise_unit(N, sr, cut, 100 + vid)
    return out
if __name__ == '__main__':
  for name in sys.argv[1:]:
      log = json.load(open(f"out_{name}/report.json"))["probes"]["log"]
      start = float(log.split("\n")[0].split()[0])
      x = A.trim(A.load_audio(f"/home/claude/test/{name}.wav", sr), sr); x = x / np.abs(x).max() * 0.9
      chip = replay(log, start, len(x) / sr)
      d_chip, _ = A.match_score(x, chip, sr)
      nvox = len(set(l.split()[1] for l in log.split("\n")))
      print(f"{name:6s}: chip commands -> {d_chip:.2f} dB vs original   ({len(log.splitlines())} commands, {nvox} sounds)")
      A.write_wav(f"chip_{name}.wav", np.concatenate((x, np.zeros(int(0.4*sr)), np.clip(chip, -1, 1))), sr)
