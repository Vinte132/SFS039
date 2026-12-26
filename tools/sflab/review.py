"""Advisory model output remains data. Never execute generated suggestions."""
import argparse
import hashlib
import json
from pathlib import Path
import urllib.request
from bench import CHIP, LINE, SCRIPTS

MODEL = "qwen2.5-coder:3b"
ROLES = {
    "network": "Assess packet loss and stale idle state.",
    "visual": "Assess remote interpolation on the first movement after idle.",
    "quota": "Explain which CPU costs remain and which might fall.",
    "regression": "Identify one missing regression case for a second player.",
}


def evidence(raw):
    report = json.loads(raw)
    if report["source"] != hashlib.sha256(CHIP.read_bytes()).hexdigest():
        raise ValueError("Stale benchmark")
    api = (SCRIPTS / "engine/api_index.tsv").read_text().splitlines()
    refs = [s for s in api if s.startswith(("net\tfunction\tgetBytesLeft\t",
            "builtins\tfunction\tcpuAverage\t", "builtins\tfunction\tcpuMax\t"))]
    if len(refs) != 3:
        raise ValueError("Review API index")
    src = CHIP.read_text()
    snippet = src[src.index("local function sendSnap"):].split("\nend",1)[0]
    remote = src[src.index("local function remoteUpdate"):].split("    local h =",1)[0]
    if LINE not in snippet:
        raise ValueError("Baseline changed")
    return dict(api=refs, baseline=snippet, receiver=remote, change="Only final idle interval 0.5 to 0.75 seconds",
                bytes=report["snapshot_bytes"], cases=len(report["cases"]), passed=report["passed"],
                warnings=[k for k,p in report["cases"].items() if p["trial"]["warnings"]])


def ask(role, facts):
    prompt = ("Review a Garry's Mod StarfallEx simulation. " + ROLES[role] +
              " Give one risk and one specific test in plain English, under 75 words. "
              "Do not invent measurements or APIs. No code.\n" + json.dumps(facts))
    data = dict(model=MODEL, prompt=prompt, stream=False,
                options=dict(num_ctx=4096, num_predict=200, temperature=0.35))
    req = urllib.request.Request("http://127.0.0.1:11434/api/generate",
            data=json.dumps(data).encode(), headers={"Content-Type":"application/json"})
    with urllib.request.urlopen(req, timeout=360) as response:
        answer = json.load(response)["response"].strip()
    if not answer:
        raise ValueError("Empty advisory")
    return answer


def collect(rows, key):
    if sorted(x["role"] for x in rows) != sorted(ROLES):
        raise ValueError("Missing or duplicate reviewer")
    if any(x["key"] != key or not x["answer"].strip() for x in rows):
        raise ValueError("Stale or empty review")
    return {x["role"]:x["answer"] for x in rows}


if __name__ == "__main__":
    p = argparse.ArgumentParser()
    p.add_argument("role", choices=[*ROLES, "collect"])
    p.add_argument("folder", type=Path)
    a = p.parse_args()
    raw = (a.folder / "bench.json").read_bytes()
    facts = evidence(raw)
    key = hashlib.sha256(raw + json.dumps(facts, sort_keys=True).encode() +
                         Path(__file__).read_bytes()).hexdigest()
    if a.role == "collect":
        rows = [json.loads(path.read_text()) for path in a.folder.glob("review-*.json")]
        result = dict(evidence=facts, model=MODEL, key=key, advisory=collect(rows,key))
        (a.folder / "report.json").write_text(json.dumps(result, indent=2))
        print(json.dumps(result, ensure_ascii=True))
    else:
        row = dict(key=key, role=a.role, answer=ask(a.role,facts))
        (a.folder / f"review-{a.role}.json").write_text(json.dumps(row))
