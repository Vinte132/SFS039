"""Compare GMan post-movement grace and idle intervals without changing the chip."""
import argparse
from concurrent.futures import ThreadPoolExecutor
import hashlib
import json
import os
from pathlib import Path
import subprocess
import tempfile
from bench import CASES, CHIP, LINE, edit, simulate
from review import ask, ROLES

SOURCE = CHIP.read_text()
GRID = [(g,i) for g in (500,400,300,200,100) for i in (500,400,450,550)]
KEY = hashlib.sha256(CHIP.read_bytes()+Path(__file__).read_bytes()).hexdigest()
HERE = Path(__file__).parent
LUA = os.environ.get("SFSIM_LUA","luajit")


def candidate(index):
    grace, idle = GRID[index]
    return edit(SOURCE, LINE, f"local every = (t - SEND.lastMove < {grace/1000}) and (1 / 25) or {idle/1000}")


def replay(index):
    src = candidate(index)
    gate = src[src.index("local SEND = "):src.index("    ST.yaw, ST.aimY = wrap180",src.index("local SEND = "))]
    remote = src[src.index("local SNAP = "):src.index('net.receive("gm_st"',src.index("local SNAP = "))]
    harness = (HERE/"replay.lua").read_text().replace("-- SEND_GATE",gate).replace("-- RECEIVER",remote)
    lines = subprocess.run([LUA,"-"],input=harness,text=True,capture_output=True,
                           check=True,timeout=45).stdout.splitlines()
    rows = [list(map(int,line.split())) for line in lines]
    if len(rows)!=240:
        raise ValueError("Incomplete replay")
    return rows


def metrics(rows):
    return dict(sends=sum(r[0] for r in rows), max_gap_ms=max(r[1] for r in rows),
                worst_start_ms=max(r[2] for r in rows), worst_stop_error=max(r[3] for r in rows))


def worker(index, folder, model):
    code = candidate(index)
    records = {}
    for case in CASES:
        with tempfile.TemporaryDirectory() as tmp:
            result = simulate(code, case, Path(tmp))
        records[case.stem] = {k:result[k] for k in ("ok","bytes","probes","warnings","errors")}
    rows = replay(index)
    data = dict(index=index, key=KEY, config=GRID[index], cases=records, replay=rows,
                summary=metrics(rows), total=sum(r["bytes"] for r in records.values()))
    if model:
        role = list(ROLES)[index % len(ROLES)]
        data["role"] = role
        data["advice"] = ask(role, dict(grace_idle_ms=GRID[index], target_hz=25,
            baseline_grace_idle_ms=GRID[0], units="stop error in thousandths of a game unit",
            replay=metrics(rows), baseline=metrics(replay(0)), simulated_gm_st_bytes=data["total"]))
    (folder/f"case-{index}.json").write_text(json.dumps(data))


def collect(folder):
    items = sorted((json.loads(f.read_text()) for f in folder.glob("case-*.json")),key=lambda x:x["index"])
    if [x["index"] for x in items]!=list(range(len(GRID))):
        raise ValueError("Duplicate or missing result")
    base = items[0]
    if len(base["cases"])<14 or not base["total"]:
        raise ValueError("Invalid baseline")
    for i,x in enumerate(items):
        if x["key"]!=KEY or x["config"]!=list(GRID[i]) or x["replay"]!=replay(i):
            raise ValueError("Stale or nonreproducible result")
        if x["summary"]!=metrics(x["replay"]) or x["total"]!=sum(r["bytes"] for r in x["cases"].values()):
            raise ValueError("Bad summary")
        x["regressions"] = [name for name,r in x["cases"].items()
                            if not r["ok"] or r["probes"]!=base["cases"][name]["probes"]
                            or len(r["warnings"])>len(base["cases"][name]["warnings"])]
        if set(x["cases"])!=set(base["cases"]):
            raise ValueError("Case mismatch")
        x["worse"] = [sum(r[k]>b[k] for r,b in zip(x["replay"],base["replay"])) for k in (1,2,3)]
        print(i,*x["config"],x["total"],len(x["regressions"]),*x["worse"],*x["summary"].values())
    (folder/"results.json").write_text(json.dumps(items))
    if base["regressions"]:
        raise ValueError("Baseline failed")


if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("mode",choices=["verify","worker","collect"])
    p.add_argument("--folder",type=Path,default=Path("out"))
    p.add_argument("--index",type=int,choices=range(len(GRID)))
    p.add_argument("--model",action="store_true")
    args=p.parse_args()
    args.folder.mkdir(exist_ok=True,parents=True)
    if args.mode=="verify":
        assert candidate(0)==SOURCE
        ordered=list(map(replay,range(len(GRID))))
        with ThreadPoolExecutor(max_workers=20) as pool:
            if ordered!=list(pool.map(replay,range(len(GRID)))):
                raise ValueError("Worker mismatch")
        print("Matched",sum(map(len,ordered)),"serial and parallel replays")
    elif args.mode=="worker":
        worker(args.index,args.folder,args.model)
    else:
        collect(args.folder)
