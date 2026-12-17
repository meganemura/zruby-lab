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
after preparing the shared RBS collection and gem signatures once.
First-use downloads are outside the timed region.
It compares diagnostics, logs and status using the normal self-check rules.
This single observation is less stable than the repeated samples.

## Measuring standalone annotations on matching source

```sh
SAMPLES=4 steep/bin/bench annotations check bulk edit
```

Leave `LAB_TYPED_DIR`, `LAB_FAST_LOAD` and `ZRUBY_RELAXED` unset. This
generates the stage 26 CLI once and reports generation time separately.
The [control](control.rb) copies the same Ruby files and replaces each
standalone `#:` with `#.`, preserving byte offsets, line numbers, split
readers, accessors and trailing comments. Before timing, a [probe](contract.rb)
passes an integer to a constructor expecting an array. Only the annotated
arm must raise a contract error. Each CLI configuration runs in each of
the four launch positions once across four measured rounds. The edit
case runs batches inside one service per configuration.

A Linux x86-64 run with CRuby 3.4.6, patched ZRuby 8e0a0dc and Steep
212eb6f used the 130-file overlay from lab revision 8baed8e. Generation
took 0.549 seconds with dependencies already built. The two generated
trees differed only at 2,864 comment markers. Median wall times after
one warmup per configuration were as follows.

| Case | CRuby | ZRuby | ZRuby control | ZRuby annotated | Annotated / control |
| --- | ---: | ---: | ---: | ---: | ---: |
| One-file check | 950.844 ms | 4,290.471 ms | 4,204.592 ms | 4,262.298 ms | 1.014x |
| 100-file check | 1,288.987 ms | 5,195.148 ms | 4,993.544 ms | 5,283.698 ms | 1.058x |
| Edit and recheck | 0.634 ms | 2.040 ms | 1.883 ms | 1.932 ms | 1.026x |

The annotated medians were higher in all three comparisons against the
control. Four samples per configuration are too few to establish a
stable overhead. Fresh checks include annotation parsing and startup.
The edit case excludes startup but loads only the service's dependencies.
A separate run of `SAMPLES=31 steep/bin/bench annotations edit` yielded
0.618 ms for CRuby, 1.975 ms for ordinary ZRuby, 1.873 ms for the control
and 2.081 ms with annotations (1.111x control). These are 31 batches
of 20 edits per service, all sharing the same process within each arm.

### Repeat with 96 remaining standalone lines containing untyped

Lab revision 13a0e8b generated 130 files in 0.543 seconds and disabled
2,919 standalone markers in the control. These measurements used the
same engine and Steep revisions as above on Linux x86-64. The first
three rows use four measured rounds after warmup. The last row comes
from a separate `SAMPLES=31 steep/bin/bench annotations edit` run.
Times are medians in milliseconds. The last column is the range of
individual annotated/control ratios for matching round numbers.

| Case | CRuby | ZRuby | Control | Annotated | Ratio of medians | Round range |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| One-file check | 980.690 | 4183.993 | 4257.128 | 4363.735 | 1.025x | 0.994–1.059x |
| 100-file check | 1329.059 | 5178.726 | 5128.472 | 5305.393 | 1.034x | 1.007–1.059x |
| Edit, 4 batches | 0.591 | 1.869 | 1.878 | 2.084 | 1.110x | 1.058–1.128x |
| Edit, 31 batches | 0.616 | 1.889 | 1.898 | 1.977 | 1.042x | 0.944–1.449x |

Enabling standalone annotations did not improve median time on these
inputs. The control differs in all standalone markers, so the comparison
cannot isolate the effect of the latest location types. The edit batches
run sequentially within each configuration's service. Matching batch
indices does not remove process variation or establish a stable overhead.

The [report](report.rb) checks status, elapsed time and matching rounds
within each input file. It reports both the ratio of medians and the
median of individual ratios. Run `ruby steep/test/bench_report.rb` to
check pairing, ordering and invalid input handling without running Steep.

## Comparing the annotated CLI

Run `MINIMAL_CLI=1 steep/bin/minimal 26` first. Use the directory printed
after `Outputs` as `out` in this example. Leave LAB_FAST_LOAD and
ZRUBY_RELAXED unset. The overlay is specific to the current checkout.

```sh
LAB_TYPED_DIR="$out/26/cli" SAMPLES=3 steep/bin/bench check edit
```

This adds a third configuration to the same run. CLI launch order rotates
each round. The edit benchmark uses one running service per configuration
and only loads the files required by that service. The annotated overlay
covers part of Steep and RBS. The ordinary ZRuby run includes existing
upstream annotations and lab patches.

One Linux x86-64 run with CRuby 3.4.6, patched ReleaseFast ZRuby
8e0a0dc, Steep 2.2.0 and RBS 4.3.0 gave these medians after warmup.
This run used the 88-file overlay from commit ba84015, before worker annotations were added.

| Case | CRuby | ZRuby | ZRuby with overlay |
| --- | ---: | ---: | ---: |
| One-file check | 977.135 ms | 4,369.611 ms | 4,592.087 ms |
| Edit and recheck | 0.615 ms | 1.905 ms | 2.031 ms |

With three samples per configuration the observed increases of 5% and
7% are preliminary. The comparison includes differences in file loading
and generated source as well as contract enforcement. It does not isolate
the cost of checking a type.

With the 130-file overlay (2,039 annotated method definitions), another
run on Steep 212eb6f gave the following medians over three samples after
warmup. Compare engines within the same run.

| Case | CRuby | ZRuby | ZRuby with overlay |
| --- | ---: | ---: | ---: |
| One-file check | 997.821 ms | 4,452.516 ms | 4,361.400 ms |
| Edit and recheck | 0.587 ms | 1.972 ms | 2.049 ms |

The annotated checker took 0.98 times the ordinary ZRuby time for a fresh
check and 1.04 times for an edit. These small changes in opposite directions
provide no clear evidence of a speedup from adding annotations.

To repeat the one-file comparison with the experimental loader, prepare
the [startup files](#investigating-startup) and regenerate the overlay with
lazy parser support. Verify it first with
`LAB_FAST_LOAD=1 steep/verify annotated commands options`. Set `out` to the
directory printed after `Generated files`, then run

```sh
LAB_FAST_LOAD=1 LAB_TYPED_DIR="$out/26/cli" SAMPLES=3 steep/bin/bench check
```

With the loader enabled for both ZRuby configurations, the medians after
warmup were 947.148 ms for CRuby, 3,708.709 ms for ZRuby and 3,894.727 ms
for annotated ZRuby. The 130-file overlay took 1.05 times the ordinary
ZRuby time in this run. The sample size is too small to infer a stable
annotation cost.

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
| self (one run, indexed compiler) | 42.519 s | 99.906 s | 2.35× |

Only the self-check row uses the optional compiler comment index.
Both engines used the locked Prism 1.9.0 signatures and returned status
zero with no type errors. This replaces an earlier measurement with
nine diagnostics from fallback Prism 2.3.0 signatures. The changed
workload prevents attributing the timing difference to the index alone.

The version command is a proxy for CLI startup. Subtracting it from
check does not isolate the time spent in the type checker. The edit
benchmark excludes worker communication and file watching.

## Investigating startup

Run `steep/bin/bench require` to profile loading Steep and its CLI on
each engine. It times one single-threaded load and subtracts nested
`Kernel#require` calls. Calls that bypass the hook, including some
`require_relative` calls, count toward their parent. Use the ranking
to find expensive loads within one engine. The timer excludes boot
and command execution.

To try the experimental ZRuby loader without rebuilding the VM, run

```sh
LAB_FAST_LOAD=1 steep/setup
LAB_FAST_LOAD=1 steep/verify quick smoke
LAB_FAST_LOAD=1 steep/bin/bench
```

The optional overlay under `.work/startup` splits Prism's generated
node definitions into groups of five in source order. It also defers
loading parser/ruby33 until Parser::Ruby33 is referenced. Prism's
internal source locations and the list of loaded features change.
The installed runtime stays untouched. Repeat setup with the flag
after changing the runtime. Omit the flag to use the ordinary runner.

In a separate run on the same host, using the same five-sample protocol,
the experimental loader gave these results.

| Case | CRuby | ZRuby with loader | Ratio |
| --- | ---: | ---: | ---: |
| version | 0.487 s | 2.839 s | 5.83× |
| check | 0.988 s | 3.990 s | 4.04× |
| bulk | 1.328 s | 4.926 s | 3.71× |
| edit | 0.611 ms | 2.031 ms | 3.33× |

The largest change is at startup. The small difference for repeated
edits is within the variation seen between runs.

## Compiler comment index

The optional `INDEX_COMMENTS=1` build indexes Prism comment offsets once
per compiler. Leading and trailing annotation lookups use binary search.
Nested parsers and comments outside source order use the original scan.
The index takes memory proportional to the number of comments until the
compiler is released. This experiment works independently of the Ruby
loader above. Leave `LAB_FAST_LOAD` unset to measure it in isolation.

For an existing patched checkout, build into a separate prefix from the
lab root. Apply the patch only once.

```sh
export ZRUBY_PREFIX="$PWD/.work/indexed"
git -C .work/zruby apply "$PWD/zruby/comment-index.patch"
(cd .work/zruby && zig build -j4 -Doptimize=ReleaseFast -p "$ZRUBY_PREFIX")
steep/setup
steep/verify quick smoke core
steep/bin/bench require
steep/bin/bench
```

In single instrumented runs, loading the original `prism/node` took
about 2.38 s with the baseline compiler and 0.21 s with the index.
These measurements cover one require call within Steep startup.
