"""Write a synthetic walk BVH in RGB MoCap's exact export format (22 joints, Y-up, cm, ZXY).

This is TEST DATA for the pipeline only. Real clips come from RGB MoCap (mocap/export.py write_bvh).
The format below follows that function: same joint names, parents, channel order and units.

    python3 make_test_bvh.py            -> test_walk.bvh (with video-like jitter) + test_walk_clean.bvh
"""
from pathlib import Path

import numpy as np
from scipy.spatial.transform import Rotation as R

JOINT_NAMES = ["Hips", "LeftUpLeg", "RightUpLeg", "Spine", "LeftLeg", "RightLeg", "Spine1", "LeftFoot", "RightFoot",
               "Spine2", "LeftToeBase", "RightToeBase", "Neck", "LeftShoulder", "RightShoulder", "Head",
               "LeftArm", "RightArm", "LeftForeArm", "RightForeArm", "LeftHand", "RightHand"]
PARENTS = np.array([-1, 0, 0, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 9, 9, 12, 13, 14, 16, 17, 18, 19])

# Approximate SMPL neutral rest joints (metres, Y-up, facing +Z, T-pose).
REST = np.array([
    [0, .93, 0], [.07, .84, 0], [-.07, .84, 0], [0, 1.04, -.01], [.10, .47, 0], [-.10, .47, 0],
    [0, 1.17, 0], [.09, .07, -.03], [-.09, .07, -.03], [0, 1.22, .01], [.11, .02, .10], [-.11, .02, .10],
    [0, 1.43, -.01], [.08, 1.35, 0], [-.08, 1.35, 0], [0, 1.52, .04], [.18, 1.38, -.01], [-.18, 1.38, -.01],
    [.43, 1.37, -.03], [-.43, 1.37, -.03], [.68, 1.38, -.02], [-.68, 1.38, -.02]])


def E(axis, a):
    return R.from_euler(axis, np.asarray(a)[:, None])


def walk(fps=30.0, seconds=4.0, speed=1.1, cadence=0.9):
    t = np.arange(int(fps * seconds)) / fps
    ph = 2 * np.pi * cadence * t
    rot = np.zeros((len(t), 22, 3))
    deg = np.deg2rad
    for side, hip, knee, foot, sh, arm, fore in ((1, 1, 4, 7, 13, 16, 18), (-1, 2, 5, 8, 14, 17, 19)):
        p = ph if side == 1 else ph + np.pi
        swing = deg(25) * np.sin(p)                       # + = leg back
        rot[:, hip] = E("x", swing).as_rotvec()
        rot[:, knee] = E("x", deg(30) * np.clip(np.sin(p - 1.2), 0, None) + deg(5)).as_rotvec()
        rot[:, foot] = E("x", -deg(10) * np.sin(p)).as_rotvec()
        down = E("z", -side * deg(70) * np.ones_like(t))   # arms from T-pose to the sides
        rot[:, arm] = (down * E("x", -deg(20) * np.sin(p))).as_rotvec()
        rot[:, fore] = E("y", side * deg(15) * np.ones_like(t)).as_rotvec()
        rot[:, sh] = 0
    rot[:, 3] = E("y", deg(4) * np.sin(ph)).as_rotvec()   # spine twist
    root = np.stack([np.zeros_like(t), .93 + .02 * np.cos(2 * ph), speed * t], axis=1)
    return root, rot


def write_bvh(path, rest, root, local_rotvec, fps):
    order, lines = [], ["HIERARCHY"]

    def visit(i, depth):
        ind = "  " * depth
        order.append(i)
        lines.extend([f"{ind}{'ROOT' if i == 0 else 'JOINT'} {JOINT_NAMES[i]}", ind + "{"])
        off = np.zeros(3) if i == 0 else (rest[i] - rest[PARENTS[i]]) * 100
        lines.append(ind + "  OFFSET " + " ".join(f"{x:.7f}" for x in off))
        lines.append(ind + ("  CHANNELS 6 Xposition Yposition Zposition Zrotation Xrotation Yrotation" if i == 0
                            else "  CHANNELS 3 Zrotation Xrotation Yrotation"))
        kids = np.flatnonzero(PARENTS == i)
        for k in kids:
            visit(int(k), depth + 1)
        if not len(kids):
            lines.extend([ind + "  End Site", ind + "  {", ind + "    OFFSET 0 0 0", ind + "  }"])
        lines.append(ind + "}")

    visit(0, 0)
    ang = R.from_rotvec(local_rotvec.reshape(-1, 3)).as_euler("ZXY").reshape(-1, 22, 3)
    ang = np.rad2deg(np.unwrap(ang, axis=0))
    lines.extend(["MOTION", f"Frames: {len(local_rotvec)}", f"Frame Time: {1 / fps:.10f}"])
    for f in range(len(local_rotvec)):
        vals = np.concatenate([root[f] * 100, ang[f, order].reshape(-1)])
        lines.append(" ".join(f"{v:.7f}" for v in vals))
    Path(path).write_text("\n".join(lines) + "\n", encoding="ascii")


if __name__ == "__main__":
    here = Path(__file__).parent
    fps = 30.0
    root, rot = walk(fps)
    write_bvh(here / "test_walk_clean.bvh", REST, root, rot, fps)
    rng = np.random.default_rng(1)
    noisy = (R.from_rotvec(rng.normal(0, np.deg2rad(1.5), rot.shape).reshape(-1, 3))
             * R.from_rotvec(rot.reshape(-1, 3))).as_rotvec().reshape(rot.shape)
    write_bvh(here / "test_walk.bvh", REST, root + rng.normal(0, .005, root.shape), noisy, fps)
    print(f"wrote test_walk.bvh and test_walk_clean.bvh ({len(rot)} frames @ {fps:g} fps)")
