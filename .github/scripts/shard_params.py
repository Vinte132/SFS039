"""Print the --param arguments for one sim-farm machine.

Usage: shard_params.py "<params>" <shard> <shards>
<params> is a ';'-separated list in sfsim's --param form: key=lo:hi[:step] or key=a,b,c.
The FIRST param is split across machines; the others go to every machine whole.
"""
import shlex
import sys

spec, k, n = sys.argv[1], int(sys.argv[2]), int(sys.argv[3])
params = [p.strip() for p in spec.split(";") if p.strip()]
if not params:
    sys.exit("no params given")

key, val = params[0].split("=", 1)
if "," in val:  # list: deal items out round-robin
    items = val.split(",")[k::n]
    if not items:
        print("SKIP")  # more machines than list items
        sys.exit()
    first = f"{key}={','.join(items)}"
else:
    parts = [float(x) for x in val.split(":")]
    lo, hi = parts[0], parts[1]
    step = parts[2] if len(parts) > 2 else None
    if step:  # split the grid points evenly: no overlap, no gaps
        count = int(round((hi - lo) / step)) + 1
        i0, i1 = k * count // n, (k + 1) * count // n - 1
        if i1 < i0:
            print("SKIP")  # more machines than grid points
            sys.exit()
        a, b = lo + i0 * step, lo + i1 * step
    else:  # continuous range: equal-width slices
        w = (hi - lo) / n
        a, b = lo + k * w, lo + (k + 1) * w
    first = f"{key}={a:.6g}:{b:.6g}" + (f":{step:g}" if step else "")

print(" ".join(f"--param {shlex.quote(p)}" for p in [first] + params[1:]))
