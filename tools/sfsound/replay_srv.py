import json, os, sys, numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import sfsynth_analyze as A
from replay import replay as replay_synth
SR = 22050; CORPUS = os.environ.get("SFSOUND_CORPUS", "corpus") + "/sound/"
def replay_emits(lines, start, N):
    out = np.zeros(N); playing = []
    for ln in lines:
        t, _, k, pitch, vol, path = ln.split(); t = float(t) - start
        if k == "E": playing.append([t, path, int(pitch), float(vol), None])
        else:
            for p in playing:
                if p[1] == path and p[4] is None and p[0] <= t: p[4] = t
    for t, path, pitch, vol, stop in playing:
        x = A.load_audio(CORPUS + path, SR); r = pitch / 100
        y = np.interp(np.arange(0, len(x) - 1, r), np.arange(len(x)), x)
        if stop is not None: y = y[: int((stop - t) * SR)]
        s = int(round(t * SR)); y = y[: max(0, N - s)] * vol; out[s:s + len(y)] += y
    return out
for name, src in [a.split("=") for a in sys.argv[1:]]:
    log = json.load(open(f"mock/out_{name}/report.json"))["probes"]["log"].split("\n")
    start = float(log[0].split()[0])
    x = A.trim(A.load_audio(src, SR), SR); x = x / np.abs(x).max() * 0.85
    em = [l for l in log if l.split()[2] in ("E", "S")]; sy = [l for l in log if l.split()[2] in ("P", "V")]
    y = replay_emits(em, start, len(x)) if em else np.zeros(len(x))
    if sy: y = y + replay_synth("\n".join(sy), start, len(x) / SR)[: len(x)] * (0.85 / 0.9)
    d, _ = A.match_score(x, y, SR)
    print(f"{name:15s} server log -> {d:.2f} dB vs original  ({len(em)} emit/stop, {len(sy)} synth cmds)")
    A.write_wav(f"chip_{name}.wav", np.concatenate((x, np.zeros(int(0.4 * SR)), np.clip(y, -1, 1))), SR)
