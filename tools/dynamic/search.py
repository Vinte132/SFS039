"""Generate and evaluate bounded, state-dependent scheduler designs."""
import argparse
import json
import math
from pathlib import Path
import random
import urllib.request

MODEL = "qwen2.5-coder:3b"
GOALS = ["avoid gaps after cost spikes", "maximize delivered visits under sustained contention",
         "reduce deadline misses without starving", "maintain cadence across frame rate changes"]
ACTIONS = ["forecast","fill","aimd","paced","reserve"]
FIELDS = dict(estimator=["ema","asymmetric","peak_decay"], backlog=["retain","expire"],
              normal=ACTIONS, pressure=ACTIONS, recovery=ACTIONS)
REFERENCE = dict(estimator="ema",backlog="retain",normal="forecast",pressure="forecast",recovery="forecast")
OUT = Path("out")


def validate(p):
    if set(p)!=set(FIELDS) or any(p[k] not in v for k,v in FIELDS.items()):
        raise ValueError("Invalid policy")
    return p


def propose(i):
    prompt = """Design a policy for visiting objects in a circular queue with a hard per-frame time check before each visit.
Choose the estimator: ema smooths cost, asymmetric learns rising cost quickly, peak_decay holds recent highs.
Choose backlog retain for one batch of missed visits or expire for fractional remainder only.
Select a dispatch algorithm separately for normal, pressure (high load or last batch missed deadline),
and recovery (first frame after a pause).
forecast caps visits by remaining time / (1.3 * cost); fill works until deadline;
aimd adds one visit on success and halves after a miss; paced spreads demand and suppresses catchup;
reserve holds an estimated visit in reserve. No policy can start work after deadline.
Return JSON with estimator, backlog, normal, pressure, recovery and a short rationale.
Use at least two different dispatch algorithms. Primary objective: """ + GOALS[i]
    props={k:dict(type="string",enum=v) for k,v in FIELDS.items()}
    props["rationale"]=dict(type="string")
    data=dict(model=MODEL, stream=False, prompt=prompt,
              format=dict(type="object",properties=props,required=list(props)),
              options=dict(temperature=0.65,num_predict=320,seed=1400+i))
    req=urllib.request.Request("http://127.0.0.1:11434/api/generate",data=json.dumps(data).encode(),
                               headers={"Content-Type":"application/json"})
    with urllib.request.urlopen(req,timeout=360) as response:
        raw=json.loads(json.load(response)["response"])
    reason=raw.pop("rationale")
    return dict(designer=i,policy=validate(raw),rationale=str(reason)[:500])


def trace(slot,seed):
    rng=random.Random(slot*1000+seed)
    fps=(30,60,90,120)[slot%4]
    kind=slot//4
    for frame in range(fps*8):
        dt=1/fps
        cost=9
        high=hold=False
        if kind==1:
            cost=26+9*rng.random()
        elif kind==2:
            cost=48 if frame%29<5 else 11
            high=frame%73<13
        elif kind==3:
            dt*=rng.uniform(.65,1.35)
            hold=frame%97 in (0,1,2)
            cost=rng.uniform(7,28)
        yield dt,high,hold,20+rng.random()*20,[cost*rng.uniform(.8,1.2) for _ in range(24)]


def evaluate(p,frames):
    validate(p)
    count=24
    visits=[0]*count
    seen=[0.0]*count
    gaps=[]
    now=credit=cost=debt=work=0.
    cursor=misses=0
    window=count
    late=held=False
    for dt,high,pause,setup,costs in frames:
        now+=dt
        factor=.5 if high else 1.
        budget=350*factor
        if pause or debt>=budget:
            if not pause:
                debt-=budget
            held=True
            credit=0.
            continue
        budget-=debt
        debt=0.
        demand=count*40*dt*factor
        bound=int(count*factor)
        due=credit+demand
        credit=min(bound,int(due))+(due%1)
        n=int(credit)
        action=p["recovery" if held else "pressure" if high or late else "normal"]
        held=False
        if action=="forecast" and cost:
            n=min(n,max(1,int(budget/(cost*1.3))))
        elif action=="aimd":
            n=min(n,window)
        elif action=="paced":
            n=min(n,math.ceil(demand))
        used=setup if n else 0
        done=0
        while done<n and used<budget:
            if action=="reserve" and used+cost>=budget:
                break
            used+=costs[done]
            visits[cursor]+=1
            gaps.append(now-seen[cursor])
            seen[cursor]=now
            cursor=(cursor+1)%count
            done+=1
        credit-=done
        if p["backlog"]=="expire":
            credit%=1
        if done:
            sample=(used-setup)/done
            if not cost:
                cost=sample
            elif p["estimator"]=="peak_decay":
                cost=max(sample,cost*.9)
            else:
                gain=.65 if p["estimator"]=="asymmetric" and sample>cost else .18
                cost+=gain*(sample-cost)
        late=used>budget
        window=max(1,window//2) if late else min(count,window+1)
        misses+=int(late)
        debt=max(0,used-budget)
        work+=used
    gaps.extend(now-s for s in seen)
    gaps.sort()
    return [round(1000*gaps[int(.99*len(gaps))],3),round(1000*gaps[-1],3),
            misses,sum(visits),max(visits)-min(visits),round(work,2)]


def trial(slot,policies):
    if set(policies)!={"reference","d0","d1","d2","d3"}:
        raise ValueError("Incomplete panel")
    results={k:[] for k in policies}
    for seed in range(12):
        frames=list(trace(slot,seed))
        for k,p in policies.items():
            results[k].append(evaluate(p,frames))
    return dict(slot=slot,policies=policies,results=results)


if __name__=="__main__":
    parser=argparse.ArgumentParser()
    parser.add_argument("mode",choices=["design","trial"])
    parser.add_argument("index",type=int,choices=range(16))
    args=parser.parse_args()
    OUT.mkdir(exist_ok=True)
    if args.mode=="design":
        result=propose(args.index)
    else:
        policies={"reference":REFERENCE}
        for i in range(4):
            design=json.loads((OUT/f"design-{i}.json").read_text())
            if design["designer"]!=i:
                raise ValueError("Mismatched inventor")
            policies[f"d{i}"]=validate(design["policy"])
        result=trial(args.index,policies)
    (OUT/f"{args.mode}-{args.index}.json").write_text(json.dumps(result))
    if args.mode=="design":
        print("DESIGN",json.dumps(result,ensure_ascii=True))
    else:
        for k,rows in result["results"].items():
            print("RESULT",k,json.dumps(rows))
