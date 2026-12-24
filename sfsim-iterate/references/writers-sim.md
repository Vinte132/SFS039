# Writer's sim: the story every sfsim run starts with

Every task that uses sfsim runs in this order. sfsim enforces it: `run`, `opt`, `sweep` and `bench` exit with
code 3 until the story holds sections 1 and 2, and `story finish` refuses to close until section 3 has a run
and section 4 is written.

```
1. Request        ->  2. Plan        ->  3. Simulation (sfsim runs)  ->  4. Final product
   Phase 0-1           Phase 2-3          Phase 4                         Phase 5 + terminal insight
```

```bash
python3 $SF/sfsim.py story init story.md --chip chip.txt --request "<the user's exact words>"
#   write sections 1 and 2 (replace the WRITE placeholders)
python3 $SF/sfsim.py story check story.md                   # "ready" before the first run
python3 $SF/sfsim.py run chip.txt -s scen.json --story story.md   # each run appends a real entry to section 3
#   add narration between run entries: what you expected, what happened and what you changed
python3 $SF/sfsim.py story finish story.md --product chip.txt --install garrysmod/data/starfall/chip.txt --html story.html
```

`--story` defaults to `$SFSIM_STORY`, then `story.md` next to the chip. `--no-story` skips the gate for
automation only (it prints a warning); never use it for work the user asked for. `selftest` is not gated.

## The narrator

Write in the first person and past tense. Use only what you had read, tested or heard by that point.
Keep the figures exactly as recorded in the run entries.

## Phase map (the framework the story follows)

**Phase 0, initial state** (section 1). Describe the files, earlier results, resource limits and open questions.

**Phase 1, anomaly detection** (section 1). Identify what the request changes about the work. Quote the user's words. Name the gap precisely (a realm, an API, an engine
rule, a missing test).

**Phase 2, test boundaries** (section 2). Distinguish what the API index establishes, what sfsim covers,
what appears under UNSIMULATED and what needs a live server. Record time, run counts and prior mistakes.

**Phase 3, goals under resource pressure** (section 2). The goals ranked, the budget each may spend, and the
first experiment with the result that would prove the plan wrong. A goal that threatens the rest is revised,
and the story says so.

**Phase 4, counterfactual simulation and principle extraction** (section 3). The sfsim runs. Between entries,
the narration states the expectation before the run and the update after it. A failed run is written as a
failed prediction, with its cause, before any fix.

**Phase 5, communicative extension** (section 4). The hand-off: what is delivered, what stayed unverified, the
2-4 in-game checks, and what details to request if a problem occurs (exact error text, file, line, trigger).

**Terminal insight** (end of section 4). One reusable principle in one or two sentences, earned by this run.
It must be specific enough to change the next run's plan.

## Writing rules (from the fiction-cowriter skill, condensed)

- Concrete over abstract: file names, line numbers, percentages from the run entries, the user's own words.
- Characters act sensibly for themselves: the user, the server, other players, the engine's rules.
- Show competence through mechanics (budgets, traces, realms), never through adjectives.
- At least one thing goes differently than expected in most stories, and it costs something real.
- No em dashes, no "not X but Y" framing, no stock body language, no summary line closing a paragraph,
  no rhetorical questions. Plain dialogue tags if anyone speaks.
- The story serves the work: minimums are 60 words for Request, 60 for Plan, 40 for Final product.
  Longer is fine when the task is long; padding is not.
- See `references/writers-sim-example.md` for a finished story (2 runs, one failed prediction, product facts).
