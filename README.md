# zruby-lab

Experiments running Ruby programs on [ZRuby](https://github.com/tenderlove/zruby).
The first experiment compares [Steep](https://github.com/soutaro/steep) 2.2.0
on ZRuby with the same revision on CRuby. All compatibility patches are
experimental. A passing example only establishes parity for that input.

## Linux setup

Use Bash, Git, curl, patch, a C compiler, libyaml development headers, GNU coreutils,
CRuby 3.4 with RubyGems and Zig. Start at the root of this repository.
The tested fallback uses Zig 0.18.0-dev.1335 (including its matching
ZIG_LIB_DIR), the default Zig GC and a fresh source checkout.

```sh
mkdir -p .work
git clone https://github.com/tenderlove/zruby.git .work/zruby
git -C .work/zruby checkout 8e0a0dc9b0e702792f86f5e8034e6ca6e5a622b3
(cd .work/zruby && bash ../../zruby/build-1335.sh -Doptimize=ReleaseFast)
steep/setup
```

The build script adapts the Zig build API and uses GitHub mirrors of
translate-c and aro with the compiler sources bundled in Zig.
The script applies patches once to a fresh checkout. Set
`FAST_GENERATOR=1` on the initial build to compile the host-side
genbuiltins tool in Debug mode. This keeps the requested optimization
level for ZRuby. The two generators produced byte-identical builtin data
on the tested Linux host.
Set `INDEX_COMMENTS=1` on the initial build to try the optional compiler
[comment index](steep/bench/README.md#compiler-comment-index). It works
with the ordinary Steep runner and the original Prism files.
For subsequent builds, reuse the checkout and Zig cache with
`(cd .work/zruby && zig build -j4 -Doptimize=ReleaseFast)`.
Set ZRUBY_PREFIX to an absolute installation prefix for a separate build.

## Checks

Install Steep 2.2.0, RBS 4.3.0 and Prism 2.3.0 in the CRuby environment.
The reference uses the pinned Steep checkout with those dependencies.
The ZRuby runner uses checksum-verified gem archives and its bundled Prism.
Run from the lab root. Start with the quick checks and add stages as needed.

```sh
steep/verify
steep/verify options expectations groups severity inline checkfile commands files bundle cli
CORE_JOBS=2 SMOKE_JOBS=2 steep/verify core smoke compare-self
```

| Stage | Coverage |
| --- | --- |
| quick | VM regressions, file operations, Psych, RBS, Unicode source locations, union types and CLI output |
| options | Compare help, command and argument errors, and missing or invalid Steepfiles |
| inline | Compare inline RBS diagnostics and test ZRuby enforcement of the same method signature |
| severity | Compare all four diagnostic thresholds, the default and a filtered success |
| groups | Check target and subgroup selection, repeated flags and signature validation scope |
| checkfile | Compare multi-file Ruby and RBS stdin edits with one and two workers |
| expectations | Compare YAML replay, stale diagnostics, deprecated RBS aliases and JSON from stdin on a Unicode path |
| commands | Compare project, annotations, CSV stats, validate, GitHub diagnostics and a two-worker check |
| bundle | Run bundle install --local, bundle exec, the generated bin/steep and upstream binstub tests |
| query | Run the upstream query CLI tests, including live daemon sessions |
| daemon | Run upstream DaemonTest with the CRuby test driver and ZRuby CLI |
| files | Compare init, vendor and binstub behavior with default and custom paths in isolated directories |
| cli | Drive ZRuby subprocesses from upstream CLI and checkfile tests using CRuby |
| core | Compare per-test outcomes, assertion counts and Minitest totals for each batch in [core-suites](steep/test/core-suites) |
| smoke | Compare stdout, stderr and status for upstream smoke projects, one worker per project |
| compare-self | Type-check Steep's source with its frozen RBS collection, downloading signatures on first use |

The stages stop on failure. Parallelism defaults to one batch or project.
Re-running `steep/setup` reuses downloaded gems and each native extension
when the compiler version, flags and preprocessed C sources match.
Builds, test copies and raw comparison outputs stay in the ignored `.work/`.

The core stage runs longer batches first. Each engine records the suite,
test name, result code and assertion count in a local file. The runner
compares sorted records and checks their count against the summary.
Use `steep/bin/core NAME` to rerun a single listed suite on both engines.
The master entry runs [27 selected tests](steep/test/core-master) covering
worker startup, dispatch, progress, file broadcasts, database queries and
signature indexing. The tests use launcher doubles to exercise worker
replacement after signature changes. The runner checks the sorted test
names against the list so missing tests fail even if both engines omit them.
Keep the list sorted with `LC_ALL=C` when updating it.

For individual checks use the commands in `steep/bin/`.

```sh
steep/bin/compare check -e '1 + "s"'
steep/bin/smoke and
steep/bin/core master
steep/verify annotated core:lsp_formatter
REFERENCE=1 steep/bin/unit type_factory
steep/bin/unit type_factory
REFERENCE=1 steep/verify cli
steep/verify annotated cli options expectations groups severity inline checkfile bundle
INTEGRATION=1 steep/bin/unit -n '/^CLITest#test_watch/'
```

Use a process supervisor that reaps orphaned children for daemon tests
in containers (e.g. Docker with `--init`). The CLI queries also start servers.

Comparisons accept a matching type error. The project comparison removes
the machine-specific prefix of the RBS core path. The two-worker check in
`commands` compares counts of progress dots and failures, allowing their
order to vary. The diagnostics themselves are compared byte for byte.
Smoke comparisons include the random success emoji.

The CLI integration tests run under a CRuby test driver. The default
subprocess is ZRuby. Use `REFERENCE=1 steep/verify cli` to exercise the
upstream CRuby executable with the locked signatures. The reference
runner keeps the host library search path available under Bundler and
uses the upstream executable for workers invoked through PATH.

The options stage checks each exit code against an expected value (0, 1
or 2). It compares stdout verbatim. For stderr it normalizes the missing
configuration timestamp, installation paths and runtime locations for
builtins and OptionParser. It keeps exception messages, frame order, method labels and the Ruby source lines
in Steep and the user's Steepfile. Raw streams remain under `.work/`.

Self-check passes `--no-daemon` so a server started by another test cannot
supply the result for the checkout. It normalizes Prism installation paths, logger timestamps and
process IDs. It validates the four possible success emoji before comparing
the remaining text. With no extra arguments it requires both engines to
report success, exit zero and use the locked signatures without fallback.
Custom arguments allow comparing diagnostics with exit status 1.

## Performance

Run `steep/bin/bench` for CLI and in-process timings or `steep/bin/bench self`
for Steep itself. See [benchmark methodology and results](steep/bench/README.md).

## Inline RBS experiment

Run `steep/verify minimal` for [twenty-six cumulative Steep subsets](steep/minimal/README.md).
Run `steep/verify annotated` to generate the annotated overlay once, compare core tests with [fixture-specific contracts](steep/minimal/README.md#annotated-verification) and self-check with the CLI contracts.
Use `BENCH=1 steep/verify minimal` to time union construction, substitution and subtype checks.

Run `"$ZRUBY_PREFIX/bin/zruby" zruby/bench/types.rb` and
`ruby zruby/bench/types.rb` with relaxed mode unset. Each pair has the
same body with and without an inline signature. The benchmark alternates
order, discards the warmup and validates each result. The ratio is
plain time divided by annotated time. It excludes startup and compilation.

To isolate parameter and return types, leave the other side untyped.

```sh
sed 's/-> Integer/-> untyped/' zruby/bench/types.rb > .work/params.rb
sed 's/(Integer, Integer) ->/(untyped, untyped) ->/;s/(Integer) ->/(untyped) ->/' zruby/bench/types.rb > .work/returns.rb
"$ZRUBY_PREFIX/bin/zruby" .work/params.rb
"$ZRUBY_PREFIX/bin/zruby" .work/returns.rb
```

On one ReleaseFast build, the integer loop took 53.7 ms without annotations
and 3.1 ms with both parameters typed. Typing only the return left it at
55.3 ms. Repeated calls to a method returning its argument took 46.9 ms
without annotations and 68.4 ms with them. These are microbenchmarks.
Steep itself uses separate signature files and inline comments that can
conflict with runtime values. In the pinned checkout, the diagnostics
array in `drivers/check.rb` receives a Hash where its annotation expects
a PublishDiagnosticsParams object.

## Bundler experiment

Run `steep/verify bundle` with Bundler and make on PATH, the compiler
recorded by ZRuby available, and the reference gems including Racc 1.8.1
installed. Each run creates two temporary projects under .work and uses
the same Steep checkout as a path dependency. It checks generation, skip,
forced replacement, execution from another directory, and type checking
before and after correcting the fixture. The comparison keeps both raw
outputs and validates the random success emoji separately.

Run `steep/setup` after updating the native adapter. The bundle stage
uses a disposable copy of the pinned ZRuby installation under .work.
Its Bundler and RubyGems patch handles ZRuby shebangs, uses buffered
reads for gzip tar entries and defers construction of the private-key
writer's cipher. Signing and network installs are untested.

Both projects run `bundle install --local --no-cache`. ZRuby installs 13
pure Ruby gems from checksum-verified archives. The harness compares
their lib directories with CRuby's unpacked copies and checks that
Steep loads the newly installed ast gem. The launcher explicitly
registers Thor's install and exec commands.

The bundle stage also builds Racc 1.8.1 from its verified archive with
ZRuby's mkmf. A [source patch](steep/patches/racc.patch) and a
[Ruby adapter](steep/lib/racc_adapter.rb) handle reduction jumps and
lexer breaks in Ruby, leaving the parsing loop in C. This avoids a
crash observed with a direct C block callback on the pinned runtime.
The test checks the exact loaded extension path and compares both
parser entry points with CRuby, including error and early-exit cases.
Other stages can still use Racc's Ruby fallback.

The bundle stage builds RBS 4.3.0 with its own extconf and the lab's
compatibility header. The launcher checks the loaded paths of both
rbs.rb and rbs_extension.so. A separate probe compares generic methods,
Unicode source positions, type rendering and syntax errors against CRuby.
The ordinary runner still uses the RBS extension from setup. Both paths
use a prebuilt Psych. The patched parser, FFI and runtime libraries use
prepared adapters or local gem metadata.

The stage compares locked gem names and checks each lockfile remains
unchanged through the CLI runs. Builtin versions, lockfile metadata and
Bundler's own summaries can differ. In the tested setup the summaries
reported 25 gems on CRuby and 24 on ZRuby. Bundler 2.6.9 counts itself
while 4.1.0.beta3 excludes itself. Both lockfiles listed 24 gem names.

## What changes on ZRuby

- Dispatch native extension calls with six to eight arguments. RBS uses
  these arities for method and type parsing.
- Attribute chained calls to the method token in ZRuby's compiler.
- Invoke custom `set_backtrace` methods from `Kernel#raise` and preserve
  the original caller locations. This lets OptionParser filter its own
  errors. Preload the lab boot code with `-r` so Steep runs as the main
  script. For existing checkouts apply any missing `zruby/call-site.patch`
  and `zruby/raise.patch` changes and rebuild before running the checks.
- Resolve included constants before falling back to Object, retain caller
  locations during qualified constant lookup, and provide ENV.to_hash.
- Preserve the symbol in `NameError#name` for missing constants raised by
  the default `Module#const_missing`. This covers unknown Steep diagnostic
  names. The [call patch](zruby/variable-call.patch) also preserves names
  on default method lookup failures. It carries Prism's variable-call flag
  through lowering, bytecode and lifting. A bare missing identifier raises
  NameError, while a missing call with parentheses or an explicit receiver
  raises NoMethodError. The bytecode version changes from 4 to 5. Rebuild
  cached bytecode. For an existing checkout, apply any missing patches in
  order inside `.work/zruby` and rebuild. The call patch depends on
  [name-error.patch](zruby/name-error.patch).
- Match CRuby JSON state selection for `to_json`. An existing state is
  reused, a hash configures a new state and other arguments select defaults.
  For an existing checkout, apply `git apply ../../zruby/json-state.patch`
  inside `.work/zruby` and rebuild. The [regression test](zruby/check-json.rb)
  runs in `steep/verify quick`.
- Build Psych and RBS against ZRuby. Bind RBS symbols locally to avoid the
  embedded parser's ABI. Forward keyword constructors through Ruby.
  The RBS teardown hook is empty in this revision. The adapter for Psych's
  struct initialization is specific to its one-argument call site.
- Use Listen polling with strong listener references until Listen.stop.
  Delay loading watchers and processor counting, enumerate direct
  diagnostic subclasses, and use ZRuby's Prism with a pinned parser gem.
- Provide Enumerable#drop and #chunk_while, POSIX process groups and sessions, and a synchronization
  backend for concurrent-ruby. These adapters are scoped to the experiment.
- Keep the original Steep inline annotations. The temporary check driver
  also allows deserialized Hash diagnostics. A generic declaration for Set
  supplies its arity without enforcing element types. Only the full runner’s
  RBS gem copy has its type comments neutralized. Rebuild with
  `zruby/untyped.patch` and rerun `steep/setup` when upgrading.

The unit runner loads the upstream test files from a copy, replacing
Bundler setup with explicit paths and invoking Minitest directly. On ZRuby
it defines the missing NoMemoryError exception class for Minitest and
keeps sealed type predicates intact in Minitest mocks and Rake file lists.
The bundle stage runs the three upstream CLI binstub tests on both
engines using their respective bundle wrappers. The test driver adds
`--local --no-cache` to installation and restores the host Ruby library
path after Bundler clears it. The generation test's final direct version
probe uses CRuby in both runs, as specified by the upstream test helper.
The stage requires seven assertions and zero skips per engine. The files
stage checks generated scripts separately without executing the bundle.

## Observed results

On x86-64 Linux with CRuby 3.4.6 and the patched ZRuby ReleaseFast build,
all 45 upstream smoke projects at Steep 212eb6f produced identical stdout,
stderr and exit status with one worker. Of these, 43 exited successfully.
Both engines returned status 1 for diagnostics-ruby-unsat and enumerator
because generated type variable numbers differed from the stored expectations.
The runner checks these exit codes, then repeats both projects with
[fixed identifier substitutions](steep/test/smoke_numbers.rb) in temporary
copies. The two replays must return 0 on both engines. The original
comparison still includes every identifier and the original exit codes.

Across targeted runs, the 54 full suites and selected MasterTest cases yielded 1,213 tests and 5,427
assertions per engine, with no failures or errors. Both skipped one
validation case for changed RBS alias resolution. The runner checks the
identity of that skip and rejects additional skips on either engine.
The separate `expectations`
stage checks [deprecated type names](steep/test/aliases.rbs) with RBS 4.3.0.
Class and module alias references report the original names while their
ranges cover the aliases in the source. The type alias keeps its own name.
All seven warnings must replay successfully. Replacing the two resolved
names with the alias names in a separate YAML file must give exit 1 with
two missing and two unexpected diagnostics.

The CLI stage passed
48 CLI tests and 11 checkfile tests with the ZRuby subprocess. The three
additional binstub tests passed on both engines in the bundle stage.
All 14 daemon tests passed with 75 assertions under a Linux child subreaper.
The file generation comparisons passed for init, binstub, skip and force.

Self-check passed with no type errors on both engines. The Steep checkout
pins Prism 2.3.0 in Gemfile.lock and Prism 1.9.0 in the RBS collection lock.
Making the locked signatures available removed nine unresolved PP diagnostics
in six files without changing the Prism runtime. Both engines still emit
the same two Steep log messages about subtype compatibility. These checks
do not establish full compatibility.
