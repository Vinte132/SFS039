# StarfallEx scheduling pilot

This lab tests an idle network change on temporary copies of G-Man Ascendant v6. The public Actions workflow uses the checked-in GMan scenarios only. Four jobs run the same local coding model with different review questions. No model response can change a chip, select a winner or execute a command.

## Reproduce

From the repository root, install LuaJIT and Python 3.10 or later. Set SFSIM_LUA to the LuaJIT executable if it is outside PATH. Keep private reports outside the checkout.

~~~sh
python3 -m unittest discover -s tools/sflab
python3 tools/sflab/bench.py /tmp/gman-bench.json
python3 tools/sflab/bench.py /tmp/tidal.json --dynamic /path/to/DynamicThink_v2_1.txt
~~~

The last command is optional. It enables the existing local profile on both temporary copies, uses an explicit viewer and owner comparison for the simulator and compares 40 and 30 Hz targets at 30, 60 and 120 FPS. Repeat on an idle host and compare windows after spawning. Timing varies with host load. Neither private chip text nor its output is needed by the public workflow.

To repeat the public test, run StarfallEx scheduling pilot from Actions. Benchmark data and the report with advisory reviews expire after seven days. Keep confirmed results here with the source revision and reproducer. The report ties each review to the benchmark, the selected API index entries and the review script. Inspect statements against the code, particularly any new constants or assumptions about packet delivery.

## Experiment 001

GMan input at bf4d2894. Run 52024639283. The only change is the final idle interval in sendSnap from 0.50 to 0.75 seconds. Preserve the 0.5 second movement grace period, 25 Hz target and available byte check. All 14 paired scenarios completed without runtime errors and the reported probes matched. The existing drive scenario still warns about a stale ST tracking expression. Scenarios without expectations are smoke tests.

| Simulated gm_st payload | Baseline | Trial |
|---|---:|---:|
| Four original scenarios | 7,830 B | 5,238 B |
| Ten scored scenarios | 129,330 B | 128,736 B |
| Total | 137,160 B | 133,974 B |

The 2.32% reduction covers only recorded gm_st bytes over this mix. No claim about total network cost or CPU. Retain the baseline. Under ideal timing after one missed idle update, consecutive received samples can be 1.5 seconds apart instead of 1 second. Actual timing also depends on frame cadence and the byte guard. Test delayed delivery, a late join and movement after idle with two real clients before considering a change.

## Optional client sampler

Append telemetry.txt starting at line 3 to a disposable copy of chips/gman/gman.txt. The test builds this copy in a temporary directory. A standalone chip would report its own load. Keep the sampler in the same instance as the code under test.

The sampler reads the owner client's moving-average CPU fraction and frame delta every quarter second. It prints approximately every five seconds. At 80% CPU load it defers logging and network sampling. maxAvg is the highest sampled moving average, maxFrame is the largest sampled delta and minFreeB is the lowest sampled remaining net allowance (-1 if unavailable). These are sampled observations. No file writes or telemetry transmission. Remove the appended block after measurement. The chip's original permissions still apply.

RF-01 through RF-10 coverage is partial. LuaJIT execution covers syntax and the exercised paths. The API index, owner realm guard, quota check, existing entity scenarios, network guard, feature checks and teardown hooks provide targeted coverage. A long-session memory soak and restricted-server tests in Garry's Mod remain outstanding.

### Review disposition

The network and visual reviews suggested testing dropped packets and resuming movement. test_packet_loss_and_wake extracts the real send gate. With synthetic calls every 10 ms, dropping heartbeat two produced exactly 1.0 and 1.5 second gaps respectively. Both allowed movement to send 100 ms after a prior update with 400 B available and blocked it with 399 B. This covers the sender only. Receiver smoothness remains unmeasured.

Discard the quota review's invented CPU numbers and the regression review's impossible time range. No CPU limit was changed. A late join requires separate coverage of the existing last-state path. Model-generated measurement claims require independent reproduction.
