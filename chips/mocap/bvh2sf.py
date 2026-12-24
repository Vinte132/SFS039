"""Bake a BVH clip (e.g. from RGB MoCap) into a StarfallEx data file for chips/mocap/mocap.txt.

    python3 bvh2sf.py clip.bvh [--fps 15] [--smooth 0] [--name NAME] [--bundle] [--truth clean.bvh]

Steps: parse BVH -> optional centered smoothing of the channels (zero lag, keeps bone lengths)
-> forward kinematics -> cm to GMod units (1 u = 1.905 cm), Y-up to Z-up -> lowest point on the floor,
root starts at the chip -> resample to --fps -> quantize to 0.1 u.
Prints the decimation error (resampled clip vs the full-rate clip) and the data size.
--truth: a noise-free BVH of the same motion; prints the error vs that truth (test data only).
--bundle: also writes bundles/mocap.txt (chip + this clip, one file to paste in game).
"""
import argparse
import re
from pathlib import Path

import numpy as np
from scipy.spatial.transform import Rotation

CM_PER_UNIT = 1.905
Q = 0.1  # quantization step (GMod units)
HERE = Path(__file__).resolve().parent


def parse_bvh(text):
    tok = text.split()
    names, parents, offsets, channels = [], [], [], []
    stack, i = [], 0
    while tok[i] != "MOTION":
        t = tok[i]
        if t in ("ROOT", "JOINT"):
            names.append(tok[i + 1]); parents.append(stack[-1] if stack else -1)
            offsets.append(None); channels.append([]); i += 2
        elif t == "End":
            names.append(names[stack[-1]] + "_end"); parents.append(stack[-1])
            offsets.append(None); channels.append([]); i += 2
        elif t == "{":
            stack.append(len(names) - 1); i += 1
        elif t == "}":
            stack.pop(); i += 1
        elif t == "OFFSET":
            offsets[stack[-1]] = np.array([float(x) for x in tok[i + 1:i + 4]]); i += 4
        elif t == "CHANNELS":
            n = int(tok[i + 1]); channels[stack[-1]] = tok[i + 2:i + 2 + n]; i += 2 + n
        else:
            i += 1
    frames = int(tok[tok.index("Frames:") + 1])
    ftime = float(tok[tok.index("Time:") + 1])
    start = tok.index("Time:") + 2
    width = sum(len(c) for c in channels)
    motion = np.array(tok[start:start + frames * width], dtype=float).reshape(frames, width)
    return names, np.array(parents), np.array(offsets), channels, motion, round(1.0 / ftime, 3)


def smooth(motion, k):
    """Centered moving average over 2k+1 frames. Zero lag; odd-reflect padding keeps linear motion at the edges."""
    if k <= 0:
        return motion
    pad = np.pad(motion, ((k, k), (0, 0)), mode="reflect", reflect_type="odd")
    kernel = np.ones(2 * k + 1) / (2 * k + 1)
    return np.stack([np.convolve(pad[:, c], kernel, mode="valid") for c in range(motion.shape[1])], axis=1)


def fk(parents, offsets, channels, motion):
    """World joint positions [frames, joints, 3] in the BVH's own units and axes."""
    T, J = len(motion), len(parents)
    pos = np.zeros((T, J, 3)); rot = [None] * J
    col = 0
    for j in range(J):
        ch = channels[j]
        trans = offsets[j][None, :].repeat(T, 0)
        axes, angles = "", []
        for c in ch:
            v = motion[:, col]; col += 1
            if c.endswith("position"):
                trans = trans.copy(); trans[:, "XYZ".index(c[0])] = v
            else:
                axes += c[0]; angles.append(v)
        local = Rotation.from_euler(axes, np.stack(angles, 1), degrees=True) if axes else Rotation.identity(T)
        p = parents[j]
        if p < 0:
            pos[:, j] = trans; rot[j] = local
        else:
            pos[:, j] = pos[:, p] + rot[p].apply(trans); rot[j] = rot[p] * local
    return pos


def to_gmod(pos):
    """BVH (Y-up, facing +Z, cm) -> GMod (Z-up, facing +X, units). Cyclic axis swap keeps handedness."""
    g = pos[..., [2, 0, 1]] / CM_PER_UNIT
    g[..., 2] -= g[..., 2].min()          # lowest point of the clip on the floor
    g[..., :2] -= g[0, 0, :2]             # root starts above the chip
    return g


def resample(pos, src_fps, fps):
    T = len(pos); dur = (T - 1) / src_fps
    t_new = np.arange(int(np.floor(dur * fps + 1e-4)) + 1) / fps
    return interp(pos, src_fps, t_new), t_new


def interp(pos, fps, times):
    f = np.clip(times * fps, 0, len(pos) - 1)
    a = np.floor(f).astype(int); b = np.minimum(a + 1, len(pos) - 1); w = (f - a)[:, None, None]
    return pos[a] * (1 - w) + pos[b] * w


def decimate(full, src_fps, fps):
    """Resample + quantize; returns (int keyframes, error per full-rate frame and joint)."""
    keys, t_new = resample(full, src_fps, fps)
    q = np.round(keys / Q).astype(int)
    back = interp(q * Q, fps, np.minimum(np.arange(len(full)) / src_fps, t_new[-1]))
    return q, np.linalg.norm(back - full, axis=-1)


def jitter(pos):
    return float(np.abs(np.diff(pos, 2, axis=0)).mean())


def bake(path, k):
    names, parents, offsets, channels, motion, src_fps = parse_bvh(Path(path).read_text())
    keep = [j for j in range(len(names)) if not names[j].endswith("_end") or np.linalg.norm(offsets[j]) > 1e-6]
    full = to_gmod(fk(parents, offsets, channels, smooth(motion, k)))[:, keep]
    remap = {old: new for new, old in enumerate(keep)}
    par = [remap.get(int(parents[j]), -1) for j in keep]
    return dict(names=[names[j] for j in keep], parents=par, full=full, src_fps=src_fps)


def lua_file(name, src, fps, names, parents, q):
    J = len(parents)
    rows = [",".join(str(int(v)) for v in q[f].reshape(-1)) for f in range(len(q))]
    return (f"-- generated by bvh2sf.py from {src} (do not edit by hand)\n"
            f"-- {len(q)} frames @ {fps:g} fps, {J} joints, units of {Q} u\n"
            "return {\n"
            f'    name = "{name}", fps = {fps:g}, frames = {len(q)}, joints = {J}, q = {Q},\n'
            f"    parents = {{{','.join(str(p + 1) for p in parents)}}},  -- 1-based, 0 = root\n"
            f"    names = {{{','.join(repr(n).replace(chr(39), chr(34)) for n in names)}}},\n"
            "    data = {\n" + ",\n".join(rows) + "\n    },\n}\n")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("bvh")
    ap.add_argument("--fps", default="auto", help="keyframe rate, or auto = lowest rate with decimation error <= --tol")
    ap.add_argument("--tol", type=float, default=1.5, help="max decimation error for --fps auto (units)")
    ap.add_argument("--smooth", type=int, default=0, help="half-window k (frames at the BVH rate); 0 = off")
    ap.add_argument("--name")
    ap.add_argument("--bundle", action="store_true")
    ap.add_argument("--truth", help="noise-free BVH of the same motion (test data only)")
    a = ap.parse_args()
    name = a.name or re.sub(r"\W", "_", Path(a.bvh).stem)

    clip = bake(a.bvh, a.smooth)
    raw = bake(a.bvh, 0)["full"]
    full, src_fps = clip["full"], clip["src_fps"]
    if a.fps == "auto":
        rates = [r for r in (10, 12, 15, 20, 24, 30, 60) if r < src_fps - 0.01] + [src_fps]
        tried = [(r,) + decimate(full, src_fps, r) for r in rates]
        a.fps, q, err = next(t for t in tried if t[2].max() <= a.tol) if any(t[2].max() <= a.tol for t in tried) else tried[-1]
        print("auto fps " + "  ".join(f"{r:g}:{e.max():.2f}u" for r, _, e in tried) + f"  -> {a.fps:g} (tol {a.tol} u)")
    else:
        a.fps = float(a.fps)
        q, err = decimate(full, src_fps, a.fps)
    back = interp(q * Q, a.fps, np.minimum(np.arange(len(full)) / src_fps, (len(q) - 1) / a.fps))

    out = HERE / "clips" / f"{name}.txt"
    out.parent.mkdir(exist_ok=True)
    text = lua_file(name, Path(a.bvh).name, a.fps, clip["names"], clip["parents"], q)
    out.write_text(text, encoding="ascii")
    print(f"clip     {out.relative_to(HERE.parent.parent)}  {len(q)} frames @ {a.fps:g} fps (source {len(full)} @ {src_fps:g}), "
          f"{len(clip['names'])} joints, {q.size} values, {len(text) / 1024:.1f} KiB")
    print(f"decimate max {err.max():.2f} u  mean {err.mean():.2f} u  (resampled + quantized vs full-rate clip)")
    print(f"jitter   {jitter(raw):.3f} -> {jitter(full):.3f} u/frame^2  (smooth k={a.smooth})")
    print(f"height   {full[..., 2].max():.1f} u tall, travels {np.linalg.norm(full[-1, 0, :2] - full[0, 0, :2]):.1f} u")
    if a.truth:
        truth = bake(a.truth, 0)["full"]
        terr = np.linalg.norm(back - truth, axis=-1)
        print(f"truth    max {terr.max():.2f} u  mean {terr.mean():.3f} u  (vs noise-free clip)")
    if q.size > 60000:
        print("WARN     over 60000 values: lower --fps or shorten the clip (Lua constant limits, chip size)")
    if a.bundle:
        chip = (HERE / "mocap.txt").read_text()
        inc = re.search(r'^--@include clips/\S+\n', chip, re.M)
        req = re.search(r'^local clip = require\("clips/\S+"\)\n', chip, re.M)
        assert inc and req, "mocap.txt must have the --@include line and the local clip = require(...) line"
        body = text.split("return {", 1)[1]
        chip = chip.replace(inc.group(0), "").replace(req.group(0), "local clip = {" + body.rstrip() + "\n")
        dst = HERE.parent.parent / "bundles" / "mocap.txt"
        dst.write_text(chip, encoding="ascii")
        print(f"bundle   {dst.relative_to(HERE.parent.parent)}  {len(chip) / 1024:.1f} KiB")


if __name__ == "__main__":
    main()
