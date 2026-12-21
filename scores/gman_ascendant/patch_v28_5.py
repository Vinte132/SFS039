#!/usr/bin/env python3
"""Builds chips/gman_ascendant/gman_v28_5.txt from gman_v28_4.txt (spec specs/gman_v28_5.md).
Every edit must match exactly once, or the script stops.   python3 scores/gman_ascendant/patch_v28_5.py"""
import os
D = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "chips", "gman_ascendant")
s = open(os.path.join(D, "gman_v28_4.txt"), encoding="utf-8", newline="").read()


def rep(old, new):
    global s
    assert s.count(old) == 1, (s.count(old), old[:80])
    s = s.replace(old, new)


def build(out="gman_v28_5.txt"):
    rep('--@name G-Man Ascendant v28.4 Cyber Ronin (all in one)', '--@name G-Man Ascendant v28.5 Cyber Ronin (all in one)')
    rep('chip = "G-Man Ascendant v28.4", realm = "owner client"', 'chip = "G-Man Ascendant v28.5", realm = "owner client"')
    rep("""    v28.4  CELLS.""", """    v28.5  POSE ROUTE: the body poses (25 poses of 19 bones) are copied once, when the chip starts, into one flat
           table of numbers (Z.PR). Each frame the poses that have weight are found once (2 or 3 of the 25) and
           only those are read. Before, all 25 pose names were walked for each of the 19 bones. The blend is the
           same arithmetic in the same order: he moves the same.
    v28.4  CELLS.""")
    # the flat preset table, built once after the poses
    rep("""    PQ[name] = q
end
local OQ = {}                       -- seq-relative overlays
""", """    PQ[name] = q
end
-- v28.5 POSE ROUTE: every pose quaternion in one flat table, flat[(pose - 1) * NB * 4 + (bone - 1) * 4 + 1 .. + 4],
-- poses in PNAMES order; met[(pose - 1) * 3 + 1 .. + 3] = the pose metrics (lowest point, centre x, centre z).
-- off / w / mo: this frame's route = the poses with weight (flat offset, weight, metrics offset), n of them.
Z.PR = { flat = {}, met = {}, off = {}, w = {}, mo = {}, n = 0, routes = 0, reads = 0 }
for i, name in ipairs(PNAMES) do
    local q, m = PQ[name], POSE[name].m
    for b = 1, NB do
        local k = ((i - 1) * NB + (b - 1)) * 4
        Z.PR.flat[k + 1], Z.PR.flat[k + 2], Z.PR.flat[k + 3], Z.PR.flat[k + 4] = q[b][1], q[b][2], q[b][3], q[b][4]
    end
    if m then Z.PR.met[(i - 1) * 3 + 1], Z.PR.met[(i - 1) * 3 + 2], Z.PR.met[(i - 1) * 3 + 3] = m[1], m[2], m[3] end
end
GMAN_PR = Z.PR                        -- (routes, reads: read by the test scenarios)
-- find the poses with weight, once a frame
function Z.PR.route(W)
    local R = Z.PR
    local off, w, mo, n = R.off, R.w, R.mo, 0
    for i = 1, #PNAMES do
        local wt = W[PNAMES[i]]
        if wt > 0 then
            n = n + 1
            off[n], w[n], mo[n] = (i - 1) * NB * 4, wt, (i - 1) * 3
        end
    end
    R.n = n
    R.routes, R.reads = R.routes + 1, R.reads + n
    return n
end
local OQ = {}                       -- seq-relative overlays
""")
    rep("""        AN.blendMoved = moving or not AN.blendOk
        if AN.blendMoved then AN.blendOk = true for b = 1, NB do
            local x, y, z, w = 0, 0, 0, 0
            local fx_, fy_, fz_, fw_
            for _, n in ipairs(PNAMES) do
                local wt = AN.W[n]
                if wt > 0 then
                    local p = PQ[n][b]
                    if not fx_ then fx_, fy_, fz_, fw_ = p[1], p[2], p[3], p[4] end
                    local s = (p[1] * fx_ + p[2] * fy_ + p[3] * fz_ + p[4] * fw_ < 0) and -wt or wt
                    x, y, z, w = x + p[1] * s, y + p[2] * s, z + p[3] * s, w + p[4] * s
                end
            end
            local l = msqrt(x * x + y * y + z * z + w * w)
            local B0 = PB[b]
            B0[1], B0[2], B0[3], B0[4] = x / l, y / l, z / l, w / l
        end end
""", """        AN.blendMoved = moving or not AN.blendOk
        local nr = Z.PR.route(AN.W)                  -- v28.5: the poses with weight, found once for all bones
        if AN.blendMoved and nr > 0 then
            AN.blendOk = true
            local F, off, Wt = Z.PR.flat, Z.PR.off, Z.PR.w
            for b = 1, NB do
                local o = (b - 1) * 4
                local k = off[1] + o
                local fx_, fy_, fz_, fw_ = F[k + 1], F[k + 2], F[k + 3], F[k + 4]
                local wt = Wt[1]
                local x, y, z, w = fx_ * wt, fy_ * wt, fz_ * wt, fw_ * wt
                for j = 2, nr do
                    k = off[j] + o
                    local p1, p2, p3, p4 = F[k + 1], F[k + 2], F[k + 3], F[k + 4]
                    local s = (p1 * fx_ + p2 * fy_ + p3 * fz_ + p4 * fw_ < 0) and -Wt[j] or Wt[j]
                    x, y, z, w = x + p1 * s, y + p2 * s, z + p3 * s, w + p4 * s
                end
                local l = msqrt(x * x + y * y + z * z + w * w)
                local B0 = PB[b]
                B0[1], B0[2], B0[3], B0[4] = x / l, y / l, z / l, w / l
            end
        end
""")
    rep("""        for _, n in ipairs(PNAMES) do
            local w = AN.W[n]
            if w > 0 then local m = POSE[n].m minZ, cx, cz, sum = minZ + m[1] * w, cx + m[2] * w, cz + m[3] * w, sum + w end
        end
""", """        local M, mo, Wt = Z.PR.met, Z.PR.mo, Z.PR.w   -- (v28.5: this frame's route, made in the blend above)
        for j = 1, Z.PR.n do
            local k, w = mo[j], Wt[j]
            minZ, cx, cz, sum = minZ + M[k + 1] * w, cx + M[k + 2] * w, cz + M[k + 3] * w, sum + w
        end
""")
    rep("    P.c0 = { Z.HC.paints, Z.HC.blits, Z.CS.visits, Z.CS.writes, Z.CS.held }", "    P.c0 = { Z.HC.paints, Z.HC.blits, Z.CS.visits, Z.CS.writes, Z.CS.held, Z.PR.routes, Z.PR.reads }")
    rep("mesh_held = Z.CS.held - P.c0[5] },\n", "mesh_held = Z.CS.held - P.c0[5] },\n        pose_route = { frames = Z.PR.routes - P.c0[6], poses_read = Z.PR.reads - P.c0[7], poses_total = #PNAMES },\n")
    open(os.path.join(D, out), "w", encoding="utf-8", newline="").write(s)
    print("ok", len(s))


if __name__ == "__main__":
    build()
