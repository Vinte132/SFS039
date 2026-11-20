#!/usr/bin/env python3
"""Extract game sound files (sound/**/*.wav|mp3|ogg) from Source VPK archives and/or loose folders.

  python vpk_sounds.py OUTDIR  <steam>/steamapps/common/GarrysMod/sourceengine/hl2_sound_vo_english_dir.vpk \
                               <steam>/steamapps/common/GarrysMod/sourceengine/hl2_sound_misc_dir.vpk \
                               <steam>/steamapps/common/GarrysMod/garrysmod/sound   [--filter vo/gman]

Pass *_dir.vpk files (their _000.vpk, _001.vpk... siblings are found automatically) or folders.
Files keep their game path under OUTDIR/sound/..., so OUTDIR is what sfsynth_mosaic.py indexes.
Your own files stay on your machine; nothing is uploaded.
"""
import os, struct, sys, argparse

SOUND_EXT = ("wav", "mp3", "ogg")

def read_cstr(f):
    b = bytearray()
    while True:
        c = f.read(1)
        if not c or c == b"\0": return b.decode("utf-8", "replace")
        b += c

def vpk_entries(path):
    """Yield (gamepath, archive_index, offset, length, preload_bytes) from a *_dir.vpk."""
    with open(path, "rb") as f:
        sig, ver, tree = struct.unpack("<III", f.read(12))
        if sig != 0x55AA1234: raise ValueError(f"{path}: not a VPK")
        if ver == 2: f.read(16)
        elif ver != 1: raise ValueError(f"{path}: VPK version {ver} not supported")
        header = 12 + (16 if ver == 2 else 0)
        data_start = header + tree
        while True:
            ext = read_cstr(f)
            if not ext: break
            while True:
                d = read_cstr(f)
                if not d: break
                while True:
                    name = read_cstr(f)
                    if not name: break
                    crc, pre, arch, off, ln, term = struct.unpack("<IHHIIH", f.read(18))
                    preload = f.read(pre)
                    full = (d.strip() + "/" if d.strip() not in ("", " ") else "") + name + "." + ext
                    if arch == 0x7FFF: off += data_start
                    yield full, arch, off, ln, preload

def extract_vpk(path, outdir, filt):
    base = path[:-len("_dir.vpk")] if path.endswith("_dir.vpk") else None
    n = 0
    handles = {}
    for gp, arch, off, ln, preload in vpk_entries(path):
        if not gp.startswith("sound/") or gp.rsplit(".", 1)[-1].lower() not in SOUND_EXT: continue
        if filt and not any(x in gp for x in filt): continue
        if arch == 0x7FFF: src = path
        else:
            if base is None: continue
            src = f"{base}_{arch:03d}.vpk"
        if src not in handles: handles[src] = open(src, "rb")
        fh = handles[src]
        fh.seek(off)
        data = preload + fh.read(ln)
        dst = os.path.join(outdir, gp)
        os.makedirs(os.path.dirname(dst), exist_ok=True)
        with open(dst, "wb") as o: o.write(data)
        n += 1
    for h in handles.values(): h.close()
    return n

def copy_folder(folder, outdir, filt):
    import shutil
    n = 0
    root = folder.rstrip("/\\")
    for dp, _, files in os.walk(root):
        for fn in files:
            if fn.rsplit(".", 1)[-1].lower() not in SOUND_EXT: continue
            rel = os.path.relpath(os.path.join(dp, fn), root).replace("\\", "/")
            gp = rel if rel.startswith("sound/") else "sound/" + rel
            if filt and not any(x in gp for x in filt): continue
            dst = os.path.join(outdir, gp)
            os.makedirs(os.path.dirname(dst), exist_ok=True)
            shutil.copyfile(os.path.join(dp, fn), dst)
            n += 1
    return n

if __name__ == "__main__":
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("outdir"); ap.add_argument("sources", nargs="+")
    ap.add_argument("--filter", action="append", help="only paths containing this text (repeatable), e.g. vo/gman")
    a = ap.parse_args()
    total = 0
    for s in a.sources:
        n = copy_folder(s, a.outdir, a.filter) if os.path.isdir(s) else extract_vpk(s, a.outdir, a.filter)
        print(f"{s}: {n} sound files"); total += n
    print(f"total {total} -> {a.outdir}/sound/")
