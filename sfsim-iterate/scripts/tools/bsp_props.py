"""Read the static prop list (game lump 'sprp') from a Source BSP file: model, origin, angles, solid."""
import struct, sys, json
def static_props(path):
    f = open(path, "rb")
    ident, ver = struct.unpack("<4si", f.read(8))
    assert ident == b"VBSP", ident
    lumps = [struct.unpack("<iiii", f.read(16)) for _ in range(64)]
    ofs, ln = lumps[35][0], lumps[35][1]
    f.seek(ofs); n = struct.unpack("<i", f.read(4))[0]
    for _ in range(n):
        gid, flags, gver, gofs, glen = struct.unpack("<iHHii", f.read(16))
        if gid == 0x73707270:  # 'sprp'
            f.seek(gofs); data = f.read(glen)
            p = 0
            nd = struct.unpack_from("<i", data, p)[0]; p += 4
            names = [data[p + 128 * i:p + 128 * (i + 1)].split(b"\0")[0].decode("latin1").lower() for i in range(nd)]; p += 128 * nd
            nl = struct.unpack_from("<i", data, p)[0]; p += 4 + 2 * nl
            cnt = struct.unpack_from("<i", data, p)[0]; p += 4
            size = (len(data) - p) // cnt if cnt else 0
            props = []
            for i in range(cnt):
                b = p + i * size
                ox, oy, oz, ap, ay, ar = struct.unpack_from("<6f", data, b)
                ptype, fl, lc = struct.unpack_from("<HHH", data, b + 24)
                solid = data[b + 30]
                props.append([names[ptype], round(ox, 1), round(oy, 1), round(oz, 1), round(ap, 2), round(ay, 2), round(ar, 2), solid])
            return {"version": gver, "entry_size": size, "props": props}
    return None
if __name__ == "__main__":
    r = static_props(sys.argv[1])
    json.dump(r, open(sys.argv[2], "w"))
    from collections import Counter
    print("sprp version", r["version"], "size", r["entry_size"], "count", len(r["props"]), "solid", Counter(p[7] for p in r["props"]))
    print("models", len(set(p[0] for p in r["props"])), sorted(set(p[0] for p in r["props"]))[:8])
