# Steep timings

Run these commands from the lab root after [setup](../../README.md).
Keep other workloads off the host while measuring.

```sh
steep/bin/bench
SAMPLES=7 steep/bin/bench check bulk
steep/bin/bench self
```

The default run compares the pinned upstream Steep executable on CRuby
with the lab's patched ZRuby launcher. It uses the ordinary runner,
outside Bundler. It includes the launcher's overhead. Ruby versions,
Prism and native adapters differ, so these are end-to-end results for
this configuration. No build or installation time is included.

The harness uses a monotonic clock, discards one warmup per engine and
reports the median of five samples. It alternates the engine order for
fresh CLI processes. Outputs, errors and exit codes must match. Raw
measurements stay in an ignored directory under .work.

| Case | What the timer includes |
| --- | --- |
| version | Fresh process running `steep version`, including library loading |
| check | Fresh `steep check -j1` on the one-file fixture with one type error |
| bulk | Same check plus 99 small classes with typed methods using Array#map and sum, 100 Ruby files and one RBS file in total |
| edit | One edit and check in a running TypeCheckService, reusing signatures. Each sample averages 20 updates alternating between the original type error and a valid return value. The harness verifies diagnostics in the timed loop. |

The separate `self` command runs the full Steep self-check once per
engine with one worker, CRuby first. It times the self-check scripts,
including local signature setup. Prime the RBS collection beforehand
with `steep/verify compare-self` to avoid timing first-use downloads.
It compares diagnostics, logs and status using the normal self-check rules.
This single observation is less stable than the repeated samples.

## Example results

On one x86-64 Linux host using CRuby 3.4.6, ZRuby 8e0a0dc ReleaseFast,
Steep 2.2.0 and RBS 4.3.0, the measured wall times were as follows.
The ratio is ZRuby elapsed time divided by CRuby elapsed time.

| Case | CRuby | ZRuby | Ratio |
| --- | ---: | ---: | ---: |
| version | 0.495 s | 5.232 s | 10.56× |
| check | 1.025 s | 6.638 s | 6.48× |
| bulk | 1.432 s | 7.491 s | 5.23× |
| edit | 0.606 ms | 2.092 ms | 3.45× |
| self (one run) | 42.693 s | 104.353 s | 2.44× |

Both self-check runs reported the same nine problems in six files and
returned status 1. Reference signatures were already cached.

The version command is a proxy for CLI startup. Subtracting it from
check does not isolate the time spent in the type checker. The edit
benchmark excludes worker communication and file watching.
