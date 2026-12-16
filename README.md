# zruby-lab

Experiments running Ruby programs on [ZRuby](https://github.com/tenderlove/zruby).
The first experiment compares [Steep](https://github.com/soutaro/steep) 2.2.0
on ZRuby with the same revision on CRuby. All compatibility patches are
experimental. A passing example only establishes parity for that input.

## Linux setup

Use Bash, Git, patch, a C compiler, libyaml development headers, GNU coreutils,
CRuby 3.4 with RubyGems and Zig. Start at the root of this repository.
The tested fallback uses Zig 0.18.0-dev.1335 (including its matching
ZIG_LIB_DIR), the default Zig GC and a fresh source checkout.

```sh
mkdir -p .work
git clone https://github.com/tenderlove/zruby.git .work/zruby
git -C .work/zruby checkout 8e0a0dc9b0e702792f86f5e8034e6ca6e5a622b3
(cd .work/zruby && bash ../../zruby/build-1335.sh)
steep/setup
```

The build script adapts the Zig build API and uses GitHub mirrors of
translate-c and aro with the compiler sources bundled in Zig. With upstream's
Zig 0.18.0-dev.1813 you can instead try the upstream build with just
[zruby/arity.patch](zruby/arity.patch) applied. Set ZRUBY_PREFIX to an
absolute installation prefix to use a separate build during setup and tests.

## Checks

Install Steep 2.2.0 and RBS 4.3.0 in the CRuby environment for comparison.
The reference runner uses the pinned Steep checkout with those dependencies.
The ZRuby runner uses checksum-verified gem archives and its bundled Prism.

```sh
LAB_SCRIPT="$PWD/steep/extensions.rb" steep/run
LAB_SCRIPT="$PWD/steep/union.rb" steep/run
steep/compare version
steep/compare check -e '1 + 2'
steep/compare check -e '1 + "s"'
steep/compare check -j1
steep/smoke and
steep/smoke
```

Each comparison retains stdout, stderr and exit codes in a new ignored
directory under .work. A type error is an expected result when both runs
report it identically. The comparison is strict, including Steep's randomly
selected success emoji. The smoke runner accepts directory names from the
upstream smoke suite and uses the checked-in expectations where present.

## What changes on ZRuby

- Dispatch native extension calls with six to eight arguments. RBS uses
  these arities for method and type parsing.
- Build Psych and RBS against ZRuby. Bind RBS symbols locally to avoid the
  embedded parser's ABI. Forward keyword constructors through Ruby.
  The RBS teardown hook is empty in this revision. The adapter for Psych's
  struct initialization is specific to its one-argument call site.
- Delay loading file watchers and processor counting, enumerate direct
  diagnostic subclasses, and use ZRuby's Prism with a pinned parser gem.
- Provide Enumerable#drop, POSIX process group setup, and a synchronization
  backend for concurrent-ruby. These adapters are scoped to the experiment.
- Neutralize static type comments in runtime sources with Ripper. ZRuby
  would enforce them as runtime contracts. Test input files and the CRuby
  reference checkout retain the original annotations.

Watch mode still needs weak references. Full CLI, language server, threaded
execution, upstream tests and self-check parity remain open.

## Upstream tests

```sh
REFERENCE=1 steep/unit type_factory
steep/unit type_factory
INTEGRATION=1 steep/unit -n '/CLITest#test_(version|check_success|check_failure)$|LangserverTest#test_run$/'
```

The unit runner loads the upstream test files from a copy, replacing
Bundler setup with explicit paths and invoking Minitest directly. On ZRuby
it defines the missing NoMemoryError exception class for Minitest and
keeps sealed type predicates intact in Minitest mocks and Rake file lists.
The test harness does not emulate out-of-memory behavior. Running without
suite names attempts the entire tree, including subprocess tests which
depend on the upstream bundle layout.

The integration runner keeps the test driver on CRuby. It overrides the
command builders to launch the ZRuby wrapper for CLI and language server
requests. This isolates subprocess behavior from test driver support.

## Observed results

On x86-64 Linux with CRuby 3.4.6 and the patched ZRuby ReleaseFast build,
all 45 upstream smoke projects at Steep 212eb6f produced identical stdout,
stderr and exit status with one worker. Of these, 43 exited successfully.
Both engines returned status 1 for diagnostics-ruby-unsat and enumerator
because their outputs differed from the stored expectations.

The type_factory suite ran 16 tests with 111 assertions on each engine.
The full unit suite still has failures. These results do not establish full
compatibility.
