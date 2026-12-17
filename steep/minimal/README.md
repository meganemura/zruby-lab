# Growing Steep from a small subset

After the normal lab setup, use Bash 4+ and host Ruby with Prism 2.3.0, parser 3.3.14.0,
RBS 4.3.0, rainbow 3.1.1 and language_server-protocol 3.17.0.6. Leave ZRUBY_RELAXED unset. Run from the repository root.

```sh
steep/verify minimal
steep/bin/minimal 18 19 20 21 22 23 24 25 26
MINIMAL_CLI=1 steep/bin/minimal 26
BENCH=1 steep/bin/minimal 6
```

Each stage starts in a fresh directory under .work. Only the selected Steep
sources go on the experiment load path. No VM rebuild is needed between
stages. The full runner remains independent.

| Stage | Added | Total files | Explicit method definitions |
|---|---|---:|---:|
| 1 | Singleton helpers and basic types | 7 | 31 |
| 2 | Union | 8 | 42 |
| 3 | Intersection | 9 | 52 |
| 4 | Boolean, literal and variable | 12 | 75 |
| 5 | Tuple and record | 14 | 96 |
| 6 | Instance, class, self and substitution | 18 | 130 |
| 7 | RBS namespace and type name, Steep named types | 21 | 183 |
| 8 | Built-in types | 22 | 196 |
| 9 | Subtype relations | 23 | 216 |
| 10 | Result branches and failure paths | 24 | 266 |
| 11 | Statistics and subtype cache | 26 | 295 |
| 12 | Type factory, interfaces, constraints and subtype checker | 36 | 605 |
| 13 | Interface type parameters and RBS-backed inheritance | 37 | 612 |
| 14 | Type variable variance and constraint solving | 38 | 620 |
| 15 | Ruby method parameters and method subtyping | 39 | 646 |
| 16 | Parameter diagnostics and source locations | 41 | 658 |
| 17 | Call arguments and diagnostic failure paths | 43 | 730 |
| 18 | Local and constant environments | 47 | 792 |
| 19 | Steep source parser, typing and branch refinement | 56 | 943 |
| 20 | Full TypeConstruction source and method body inference | 62 | 1,117 |
| 21 | Class definitions, return types and ignore comments | 65 | 1,167 |
| 22 | Steepfile, targets, groups and file loading | 74 | 1,331 |
| 23 | Incremental Ruby and RBS updates | 76 | 1,382 |
| 24 | RBS syntax and ancestor errors, recovery after edits | 77 | 1,453 |
| 25 | Signature validation and diagnostic clearing | 78 | 1,501 |
| 26 | CLI diagnostic formatting and source ranges | 84 | 1,521 |

The last stage includes 1,485 definitions from Steep and 36 from RBS.
Stages 9–11 construct relations and supply predetermined branch outcomes.
They check reversal, short-circuiting, failure paths and cache isolation
by type variable bounds.

Stage 12 runs Steep::Subtyping::Check in both directions for nil and
Integer | nil, then for tuples and records containing those types. Each
case runs twice to verify cache reuse. The reverse cases must fail at
Integer <: nil. The harness supplies a quiet logger and a factory subclass
that accepts already absolute names unchanged. These cases need no RBS
environment, aliases or ancestor lookup.

Stage 13 adds 15 checks with a separate, real RBS environment built from a
small in-memory signature. These cover direct and transitive inheritance,
module inclusion, a class alias, covariance, contravariance, invariance and
substitution through a generic superclass. Compare verdicts and failure
paths across engines. Four type parameters also round-trip through the
Steep factory with their names and variances intact.

Stages 13–26 load the RBS 4.3.0 library and its native extension. ZRuby
uses the pinned dependencies and boot adapters from the lab setup. The
counts above cover the generated files only. Both RBS namespace and type
name sources must come from the generated tree exactly once. The rest
of RBS is a dependency and receives no generated annotations.

Stage 14 infers variance from `^(X, Z) -> [Y, Z]`. For bounds from Child
to Parent, the constraint solver must choose Parent for X and Child for Y.
Z occurs in both positions and is invariant. Reversing the bounds must
raise UnsatisfiableConstraint with the failing relation and variable.

Stage 15 uses the parser gem’s Ruby 3.3 grammar for method definitions and
RBS for signatures. It checks parameter binding and 15 method subtype pairs,
including keyword arguments, rest arguments, blocks and generic methods.
Compare both the failure class and the ordered path through the result tree.
The generator resolves explicit RBS `use` imports when emitting inline
method and reader types. Wildcard imports are outside this subset.

Stage 16 uses Prism to extract Base and the three parameter diagnostic
classes from Steep’s diagnostic/ruby.rb. Both variants use the same slice.
No diagnostic registry is loaded. Five invalid definitions check codes,
messages, source spans and character positions, including Japanese names.

Stage 17 feeds 14 parsed calls into SendArgs, including keyword rest,
safe navigation, Japanese identifiers and multiple errors per call. It
checks argument binding, missing and extra arguments, and type mismatches.
The harness only handles integer, string and symbol literals. It uses
Literal#back_type for widened values, checks each relation with Steep and
constructs ArgumentTypeMismatch for failures. The full expression inference
pipeline is outside this stage. Compare codes, messages, failed relations,
source text and columns across all three variants.

Keyword argument pairs hold a parser node and its expected AST type.
The [keyword probe](keyword_probe.rb) checks that indexing returns the
stored pair and that out-of-bounds lookups in either direction return nil.
The positional argument consumer keeps a required node in the CLI.
When an argument is unexpected, the diagnostic path reads `node.type`.
Only the unit fixture for empty calls allows a missing node.

SendArgs implements two RBS readers as ordinary methods. Generated signatures
use the declared reader types. For diagnostic subclasses, ZRuby requires the
same storage type for @node as in Base, so their generated reader contracts
also allow nil. The upstream InsufficientKeywordArguments readers method_name
and method_type have no matching RBS or assigned value here and use nil.

Stage 18 checks constant lookup, reassignment and joining environments
where a local has two possible types or exists in only one branch.
Stages 18 and 19 extract only SPECIAL_LVAR_NAMES from TypeConstruction.
Stage 19 parses a method through Steep::Source with Prism, seeds the
parameter as Integer or nil and verifies that LogicTypeInterpreter
narrows the variable independently in both branches.

Stage 20 loads the entire TypeConstruction file. The harness supplies
an Integer receiver, a boolean parameter and a small RBS environment
with a synthetic Integer#convert(Integer) returning String. Steep
synthesizes each of 11 parsed method bodies, including the argument
expressions. Three must report Ruby::ArgumentTypeMismatch on the
offending variable. Guarding an optional integer with `if x` makes
the call valid. Only the selected diagnostic classes are present.
This stage does not infer the surrounding method declaration or run
a project-wide check.

Stage 21 checks 12 complete Ruby class snippets through
`TypeCheckService.type_check` using a small in-memory RBS environment.
Steep builds the top-level context and resolves the method signature
`Formatter#format: (Integer) -> String`. The tests inspect the inferred
parameter type and source index, distinguish implicit and explicit returns,
and cover undeclared, missing and wrong-arity methods plus an endless
definition. Compare raw errors with `SourceFile#diagnostics` after applying
matching, mismatched, redundant and range-based ignore comments. This stage
uses a prebuilt signature environment and does not load a Steepfile.

Stage 22 parses a generated Steepfile with two targets and a nested group.
Overlapping patterns must yield each file once. Excluded directories
contain deliberately invalid Ruby and RBS. The app target loads core RBS
and the selected project signatures, then checks both Ruby files.
The tasks target tests file selection and the pathname library setting.

This stage loads all Ruby diagnostics. ZRuby uses `Base.subclasses` in
place of `ObjectSpace.each_object`. All 57 classes inherit directly from
Base at this revision. Compare their sorted names with CRuby and check
the severity of MethodBodyTypeMismatch. Only the ERROR constant is needed
from LSPFormatter. The generated annotations allow nil for an unset
`library_configured?` and shared node storage. The forwarding diagnostic
uses optional keywords, losing the exclusivity of the upstream overloads.

Stage 23 keeps one TypeCheckService alive across edits. The first batch
inserts a Japanese comment with an emoji, then inserts `.to_s` on the
shifted line. The service must apply the edits in order, remove the
header across a line boundary and accept a whole-file replacement
without a range. The test checks the exact contents and the return of the
original diagnostic. It uses the change converter directly.

Returning an Integer where String is declared produces a diagnostic. Editing the Ruby
body to call `to_s` clears it. Changing only the RBS return type to Integer
reverses the expected and actual types while preserving the edited body.
Restoring the signature clears the error again. The harness calls the
service directly and explicitly rechecks files after each update.

Stage 24 breaks the RBS return type syntax and then tests a missing
superclass. Both targets see the shared signature, so each reports one
error and the aggregate contains two. After each repair the app returns
to LoadedStatus, the diagnostics clear and the edited Ruby passes again.
The generated annotation for `Signature.from_rbs_error` allows a nil
factory because SignatureService explicitly passes nil for parsing errors.
The upstream signature requires a factory.

Stage 25 loads RBS before defining Signature::Validator, which references
RBS constants in its class body. A missing return type name and an Array
with two type arguments both load successfully. Explicit validation of
the app target must report UnknownTypeName and InvalidTypeApplication
respectively. Validate the restored signature again to check that stale
errors disappear.

Stage 26 uses the full LSPFormatter to convert Ruby and RBS errors to
the data consumed by DiagnosticPrinter. It prints code excerpts and
GitHub Actions annotations with colors disabled. No server is started.

## Running the full CLI with the generated files

Set `MINIMAL_CLI=1` with stage 26 to run the full Steep executable
on CRuby, ordinary lab ZRuby and ZRuby with an annotated overlay.
The overlay adds 46 files covering startup, logging, the CLI, drivers, type inference,
worker launchers, target selection, the master, type check workers and
the daemon configuration and server.
Together with the subset this gives 130 files and 2,039 annotated method
definitions. Remaining dependencies load from the normal lab setup.

The generator writes `26/untyped.tsv` with a relative path, generated line
number and comment for each standalone `#:` line containing the word
`untyped`. On 212eb6f this gives 5 lines in 1 file, down from 274
lines in 67 files. This counts attributes and overloads separately and omits
trailing comments on expressions. It does not measure runtime enforcement.

Across 28 Steep files, 47 equality methods use [structural
interfaces](sig/equality.rbs) for the operation each guard calls.
Logic::Base, two name comparisons and three method parameter comparisons
read `class`. The other guards call `is_a?`.
The [equality probe](equality_probe.rb) exercises both `==` and `eql?`
with direct BasicObject subclasses that implement only the required
operation. It covers AST types, parameter lists, functions, blocks and
subtyping relations. A relation with identical endpoints must also equal
its reversal. The previous `::Object` annotations rejected these peers at
method entry. Steep checks the interfaces statically. In a separate
runtime probe with a bare BasicObject, ZRuby reached the call to
`is_a?` and raised NoMethodError there.
Steep cannot infer field readers from `other.class == self.class`. In the
generated copies of `ast/types/name.rb` and `type_inference/method_params.rb`,
each read after that guard uses an explicit `#: instance` assertion on the
receiver. This assumes the peer reports its real class. The probe checks
rejection of a class-only peer and equality with a duplicate for all five
comparisons starting at stage 19.

Stage 7 also checks the RBS gem copies of Namespace and TypeName against
a peer that implements only `is_a?`, duplicates and relative names.
TypeName delegates JSON generation to String. The optional state argument
has type `top` because even unrelated objects are valid and select default
settings. The [JSON patch](../../zruby/json-state.patch) fixes that fallback
in ZRuby. Tests include non-ASCII text, ASCII escaping via a hash or an
existing state and automatic serialization via `JSON.generate`. These gem
copies run in the minimal suite outside the focused Steep self-check.

The shared Equatable module also accepts `_ClassReader` for both `==` and
`eql?`. Its generated copy asserts `::Object` only when reading instance
variables after the class check. This assumes a truthful class reader on
the ten SendArgs classes that include the module. Stage 19 and later check
all ten against a class-only peer and a duplicate with the same hash.
Positional and keyword splats with identical fields must compare unequal,
as must two unexpected keywords with different names. Outside the static
contract, both comparisons with a bare BasicObject must raise NoMethodError
for the missing class reader.

The [subtyping refinements](subtyping_signatures.rb) replace 55 lines
containing `untyped`. General results and diagnostics use the existing
covariant bound `Relation::_Subject`. Statistics track AST type relations.
Two diagnostic constructors and their readers follow the values supplied
by TypeConstruction. MethodReturnTypeAnnotationMismatch receives the
declared return type in `method_type`, the annotated return type and the
subtyping result. UnexpectedDynamicMethod receives an RBS type name and
a method symbol. Both constructors take a parser node.

The [TypeConstruction signatures](construction_signatures.rb) cover the
constructor, context changes, calls, splats, literals and type conversions.
Two overloads of `eliminate_vars` preserve the distinction between a method
type and an AST type. The [runtime probe](construction_contract.rb) checks
multiple assignment targets, a block returning a Pair, and rejection of an
integer in place of a parser node. ClassModuleMismatch can receive an
unresolved name. MethodReturnTypeAnnotationMismatch re-reads an optional
annotation in a block, so its annotation field also allows nil.

TypeConstruction has no remaining standalone annotations containing
`untyped`. The generated annotated tree and focused project share two
one-line Ruby edits. The upstream checkout and plain tree stay unchanged.
`with_method_constr` reads `module_context.instance_type` directly because
Context requires a module context. `absolute_name` returns `RBS::TypeName?`.
If resolution fails, the caller skips the two name predicates and takes
the existing logging branch.

The [resolution probe](resolution_probe.rb) runs three edits in one service
on upstream CRuby, ordinary ZRuby and annotated ZRuby. It resolves Example,
requests a missing implementation target, then restores Example with a
bad return value. It checks the resolved name, method receiver type,
diagnostic classes and the missing-name log after removing its timestamp.
This exercises the service directly, before CLI severity filtering.

Typing.summary takes a parser node. The resolution probe checks the
summary of the class declaration after each edit. It also checks the
pinned debug helper `Typing#dump`. The helper writes a header and then
calls the missing `nodes` reader, raising NameError with name `:nodes`.
The lab preserves this failure. Its writer interface requires `puts` for
a string. The upstream body is inside a Steep ignore region, so the
focused check covers callers and the runtime probe checks the partial
output and exception.

LocatedValue equality
requires the same type predicate as the AST comparisons. Tuple and Union
discard the location passed to `with_location`. Var.fresh also ignores
its location keyword. These three arguments use RBS `top` to accept any
value while preventing assumptions about its methods in the body.
The minimal exercise checks copies with nil and opaque locations.

The [database signatures](database_signatures.rb) distinguish a symbolic
role in the duplicate detection key from the integer encoding of role and
kind in a worker response. All 13 CustomMethods constructors return records
with the fields they actually send. The [database probe](database_probe.rb)
round-trips a worker response through JSON, merges duplicate diagnostics
from source and signature checks and queries the result. A skipped update
with nil values keeps the previous entries. Empty arrays clear the source
result while preserving the signature diagnostic. Removing the file clears
the remaining diagnostic and the checked status.

The [diagnostic name probe](diagnostic_name.rb) checks that two lookups
of a removed diagnostic warn twice and return the same subclass of Base.
An unrelated missing diagnostic must raise NameError with the requested
symbol. The lab's [ZRuby patch](../../zruby/name-error.patch) stores it
when the default constant lookup fails.

The [statistics report](sig/stats_report.rbs) describes cache counters,
optional memory usage and ranked arrays. Rounded timings use the
`Integer | Float` result inferred for `round(4)`.
The four named failures accept symbols, and unsatisfied constraints use
the exception's declared readers. A skipped branch always raises when
asked for a failure path. The Expand helper keeps its upstream generic
signature. The constructor infers the whole relation as `R` and intersects
the argument with the relation type required by the base class. Both paths
yield the original relation, so a block receiving `Relation[String]` can
call `upcase` on either side.

Starting at stage 19, the generator uses a local
[SourceIndex signature](sig/source_index.rbs) for the upstream implementation.
This replaces 27 standalone lines containing `untyped`. Constant entries use
RBS type names. Method entries take instance or singleton method names.
Definitions and references are identity sets of parser nodes. Merging two
entries returns the receiver, while merging a child index returns the updated
integer count. The upstream checkout and its own signatures stay unchanged.

Five other refined signatures belong to `Expectations::Diagnostic`. Saved
YAML diagnostics have string keys. The internal representation has symbol
keys and may include tags, related locations and a code description.
The sort key has four integer coordinates, a code, a severity and a message.

The CLI contract probe writes the paths of Steep files loaded from the
ordinary lab libraries to `26/remaining.txt`. At startup on 212eb6f this
lists 14 editor integration files. Later lazy loads are outside this count.

The generator keeps the startup patch for Listen and Concurrent. It expands
the `log_output` accessor into a getter and three setter overloads for
IO, StringIO and String paths. The setter opens paths before passing the
result to `new_logger`, which has two stream overloads. The
[logging probe](log_contract.rb) checks both loggers, level preservation,
in-memory capture, append mode, restoration and rejection of an integer
by the setter. It runs in a separate process under the generated CLI.

TaggedLogging
forwards arguments to Logger via `...`, so the generated constructor uses
rest types for the lab's calls. These unions lose the association between
individual positions or keyword names and their types.

The generator preserves the lab's Check patch and types its unused targets
reader as nil. It resolves wildcard imports for transport and service
classes explicitly and uses the mutex type from ChangeBuffer's required
interface. Master#start_type_check accepts two keyword combinations.
The generated signature retains the common required keyword and makes
the others optional, losing the constraint on which groups go together.

Five files share output contracts across the CLI and unit trees.
DiagnosticPrinter, BaseFormatter, Init, Vendor and Stats accept IO and StringIO.
The static RBS uses a union. On ZRuby 8e0a0dc, a check with two named
class operands can be dropped, so the generator emits separate inline
method overloads for the two streams. Init has four overloads for the
independent stdout and stderr choices. Vendor adds stdin for eight combinations.
Reader annotations retain the
union. The runtime check is at method entry.

The [output probe](output_contract.rb) exercises all four combinations,
constructs a printer with a StringIO and requires an integer output to
fail in DiagnosticPrinter#initialize.

The [vendor probe](vendor_contract.rb) exercises all eight combinations,
checks the initial nil directory and false clean flag, then assigns a
Pathname and true. It checks the deprecation message and successful exit
before verifying that assigning an Integer to vendor_dir raises TypeError.

Before checking files, the [index probe](index_contract.rb) merges two
structurally equal constant references and checks that both nodes survive.
An Integer passed as a definition must then fail the parser node contract.
A separate ZRuby process verifies that every
generated file is loaded and that passing an Integer as CLI argv
triggers an Array contract error. Another process checks the diagnostic
round trips, the one-based YAML line and the sort key. It passes an Integer
to `from_hash` and requires a Hash contract error. This tests the outer
type, leaving nested data validation to the round-trip checks.

The three CLI runs must exit 1
for the formatter in code and github modes, with the diagnostic body
also found in the annotated subset output. All must exit 0 for the
valid file. The two-worker case checks both files and must emit one
success mark and one failure mark. Compare stdout after normalizing
their order and the random success emoji. Require empty stderr even
when the status matches because a worker exception can leave the CLI
reporting success. Raw streams and statuses remain
in the stage directory. See [timings](../bench/README.md) to reuse the
overlay for benchmarks. To compare upstream smoke projects against
CRuby, set `out` to the directory printed by the minimal runner and run

```sh
LAB_TYPED_DIR="$out/26/cli" steep/bin/smoke
```

To build once and check the return annotation test suite and the three
upstream projects covering `Ruby::UnexpectedDynamicMethod`, run

```sh
steep/verify annotated core:type_construction smoke:diagnostics smoke:class smoke:module
```

Each `smoke:PROJECT` selects a directory under the pinned upstream
`smoke` tree containing a Steepfile. The runner compares stdout, stderr
and exit status against CRuby, including stored expectations when present.

With the 130-file overlay and Steep 212eb6f, all 45 smoke projects
matched CRuby on stdout, stderr and exit status. Both engines returned
1 for diagnostics-ruby-unsat and enumerator because of differences
from the stored expectations. Both reported `Ruby::UnsatisfiableConstraint`
with different type variable numbers than the fixtures. The first project
printed `A(1)` and `B(2)` where the fixture has `A(2)` and `B(3)`. The second
printed `U(5)` in b.rb where the fixture has `U(3)`. The comparison retains
these numbers. The other 43 projects returned 0.

The smoke runner checks the pinned exit status as well as parity. For
the two status-1 projects it runs a second comparison, using a temporary
YAML file under `.work`. The [replay helper](../test/smoke_numbers.rb)
changes just the identifiers listed above in the corresponding constraint
message. It reads the upstream fixture independently of both engines'
output. The replay must return 0 with the two expected diagnostics in
diagnostics-ruby-unsat and three in enumerator.

A third run uses `--format=github` without expectations and must return 1.
The [formatter check](../test/smoke_github.rb) compares locations, codes,
severity, multiline messages and multiplicity against the replay fixture.
Both engines print two errors for diagnostics-ruby-unsat. In enumerator
each constraint error appears twice, giving five errors across two files.
The raw streams must also match byte for byte between engines.
The upstream checkout remains unchanged. To rerun just these checks, use

```sh
steep/verify annotated smoke:diagnostics-ruby-unsat smoke:enumerator
```

Set `SMOKE_JOBS=4` to compare four projects concurrently. Each output
directory is printed alongside its project name so the raw streams and
exit codes can be traced even when the progress lines interleave.

### Annotated verification

```sh
CORE_JOBS=2 steep/verify annotated
steep/verify annotated commands files smoke
steep/verify annotated cli options expectations groups severity inline checkfile
steep/verify annotated compare-self
steep/verify annotated bundle
```

The first command runs `core` then `compare-self`. Each invocation builds
the stage 26 files once in a fresh directory, without running the smaller
stages or rebuilding ZRuby. Leave ZRUBY_RELAXED unset. The CRuby
reference uses the upstream sources.

The `bundle` stage runs the generated sources through the offline Bundler
fixture. Generated Namespace and TypeName files take precedence over those
in the installed RBS gem. The entry point and native extension must still
come from the installation. The ZRuby bundle wrapper checks the generated
files at exit for each Steep invocation.

To combine annotations with the [experimental loader](../bench/README.md#investigating-startup),
run `LAB_FAST_LOAD=1 steep/setup` first, then
`LAB_FAST_LOAD=1 steep/verify annotated commands options`. Regenerate
older CLI trees before enabling this mode. The generated Steep entry point
handles the lazy parser require and takes precedence over the startup copy.
A probe checks generated file coverage and lazy Ruby33 loading before
the selected stages run.

To type-check the alternative RBS declarations against disposable copies
of the Ruby implementations, run

```sh
LAB_CHECK_SIGNATURES=1 steep/verify annotated compare-self
LAB_CHECK_SIGNATURES=negative steep/verify annotated compare-self
```

Each engine checks a [disposable project](check_signatures.rb) with the
locked collection. The [shared signature loader](signature_refinements.rb)
selects SourceIndex, four subtyping refinements, 28 equality refinements,
four diagnostic printer files, Init, Vendor, Target, Group, the Steep entry point,
TaggedLogging, SendArgs, Check, DriverHelper, Expectations and LSPFormatter.
It also checks eight more files that use source locations.
TypeConstruction, Typing, TypeCheckDatabase, CustomMethods, Source, Equatable,
SignatureChangeDetector, WorkerProcess, CommandSocket, Query, Daemon::Server,
BaseWorker, TypeCheckWorker, Master and WorkDoneProgress bring the focused
check to 71 upstream
implementations plus the [equality](equality_probe.rb),
[Expand](expand_probe.rb), [keyword](keyword_probe.rb),
[printer](printer_probe.rb), [location](location_probe.rb),
[change](change_probe.rb), [wire](wire_probe.rb),
[fingerprint](fingerprint_probe.rb) and [source](source_probe.rb) callers,
their 80 signatures and a
[Rainbow overload](sig/rainbow.rbs). The minimal runtime test also checks
object identity and the resulting uppercase strings for Expand.

The [query fixture](query_fixture.rb) runs the CLI against a temporary UNIX
socket for each engine. A scripted peer checks the request ID, method and
parameters, including absolute paths and zero-based hover coordinates.
The fixture checks exact JSONL for a file awaiting diagnostics, a non-ASCII
diagnostic, an empty definition list and a null hover result. Removing the
socket checks stderr and exit status 1. The fixture does not run a daemon.
The generated Query driver annotates each local request separately and
uses the recursive decoded JSON type for the response. The diagnostics
branch asserts the existing query result type.

Run `REFERENCE=1 steep/verify query` and `steep/verify annotated query` under
a process supervisor to compare the upstream CLI tests with real daemons.
The query stage selects the same tests as the query subset of `cli`.
The generated daemon signatures assume JSON objects for protocol messages
and allow nil at end of input. The typecheck handler asserts the parameter
shape after dispatch. The change code permits nil because a hash lookup
can miss. The transport probe checks codes 1, 2 and 3 for creation,
modification and deletion, and verifies response selection and EOF.

BaseWorker uses the same job type for its queue and handler. The queue
interface ignores the return value of `<<`, as in the Thread::Queue
signature. After the `respond_to?(:id)` guard, the error path asserts an
ID reader on the job. TypeCheckWorker specializes the queue to its four
job classes and asserts the payload shapes after dispatch. Worker results
use the formatter's diagnostic record before and after serialization.
The [shutdown probe](worker_probe.rb) keeps one job running while a second
waits. Both an explicit exit and a closed pipe must allow the first job to
finish and skip the second.

The [progress signatures](progress_signatures.rb) distinguish the token
creation request from updates. Begin events include the title and a false
cancellation flag. Reports include an integer percentage. End events omit
the percentage. All three allow a message. The worker probe checks the
full sequence, including retaining 60 percent when the next percentage is
nil and resetting to zero when zero is supplied explicitly.

The startup record models the three optional capability flags that
Master reads. The reader returns nil before assignment. The worker probe
checks the empty CLI defaults and enables progress, file watching and
related diagnostic information one at a time. It checks the watcher flag,
queued progress and diagnostic contents without starting an editor or
modifying the original diagnostic.

The [master refinements](master_signatures.rb) use the same transport
classes for construction and the reader and writer attributes. Worker and
command socket messages use decoded JSON values. The shared job and
outbound message hashes keep opaque values because they also carry Ruby
objects before serialization. Local assertions narrow responses and
worker messages after dispatch. The only call to `send_request` in the
pinned master sends a file typecheck request. Its parameters are optional.
The worker probe registers two requests in a group and delivers a false
result and an error in reverse order. It checks that an unrelated ID is
ignored, the callback runs once in request order and the completed group
is removed before a duplicate response arrives.

The [transport probe](transport_probe.rb) sends consecutive frames through
a pipe and checks non-ASCII paths, nested values, a null result and the
JSON-RPC version added by the writer. WorkerProcess and CommandSocket
accept symbol-keyed hashes for outgoing messages. Values remain opaque
because the writer serializes them. WorkerProcess reads a recursive JSON
value with symbolized keys. The reader delivers even a top-level array
before message validation. A UNIX socket pair exercises writes before and
after session close and a disconnected peer. A separate
[negative probe](worker_contract.rb) checks that annotated ZRuby rejects
an integer at the worker send boundary.

DriverHelper waits for a matching ID or a predicate. The transport probe
checks callback order for unrelated replies and notifications, skipping
a nonmatch, raising on an unexpected ID and resuming at the next frame.
A reply containing a null result still returns a hash. End of input before
a match returns nil. The predicate can inspect any decoded JSON value.
For ID-based waits the hash values remain opaque. In the generated Check
copy, the two notification branches assert the payload shapes for
diagnostics and window messages after dispatching on the method name.

The [source probe](source_probe.rb) checks the tokens Prism 2.3.0 passes
to Steep's parser builder. Each token pairs a string with a
`Parser::Source::Range`. The builder returns the same string object.
The parser shim leaves the inherited `value` method untyped, so a runtime
check verifies the pair and the result. The probe checks the parsed values
of an escaped string, a symbol, a character literal, a word array and a
heredoc with a non-ASCII character.

The [fingerprint signatures](fingerprint_signatures.rb) describe RBS directives,
declarations and nested annotations, plus inline declaration tuples. RBS
4.3.0 gives the inline parser's fingerprint an `untyped` return type, so
the static check cannot verify its shape. Inline member fields remain
opaque (`top`). The runtime probe checks that a syntax error preserves the
previous RBS fingerprint and restoring the same signature causes no update.
Changing a nested annotation triggers an update. Ordinary RBS documentation
does not. For inline RBS, adding a comment above a method signature or
changing its return type triggers an update. Editing only the body does not.

The [printer signatures](printer_signatures.rb) specify a range with line
and character coordinates, integer severity, message text and an optional
string or integer code. They also allow a code description, tags and
related locations. The generated tree and focused project both replace two
local type comments. Check reads an array of records with a string URI and
a diagnostic array. LSPFormatter builds diagnostics with a required integer
severity. Expectations returns the same record shape from `to_lsp`.
The upstream checkout stays unchanged. These nested field checks are static.

The abstract formatter declares `print` but has no
Ruby body, so the six refined declarations produce five inline annotations.
Both output formats receive empty messages with a missing or numeric code.
An empty message splits into no lines. The focused check allows a nil
header because Rainbow 3.1.1 calls `to_s` on its argument. The overload
is local to the disposable project.

RBS 4.3.0 declares both child key parameters of `Location` contravariant.
Nine files can accept `Location[bot, bot]` because they require no specific
child keys. The location probe passes a location with a required `:name`
and an optional `:comment` through TypeAssertion. Its reader still allows
lookup by symbol, which can return nil. Adding an arbitrary required key
through the reader is a static type error. This change removes 32 lines
containing `untyped` without adding runtime checks of child keys.
Two signature diagnostics delegate `relation` to their subtyping result
and now use the same subject bound as the result.

The negative run calls `even?` on both strings in the Expand probe and
on the first element of an indexed keyword pair in the disposable copy.
It also calls `even?` on the string returned by the source builder.
It replaces the printer probe's URI and dump writer with integers and attempts to
add a required child in the location probe. It changes one edit column
from an integer to a string. The wire probe passes a symbolic role where
the packed code must be an integer, calls `even?` on the request ID and
passes an integer to the session writer. It also calls `keys` without
checking whether the reader reached end of input and enqueues an integer
in a worker specialized for strings. A response with a symbol ID must
also fail the string or integer ID check. The progress probe changes the
percentage from an integer to a string. The wire probe also supplies a
string for the Boolean `workDoneProgress` flag.
The fingerprint probe calls `upcase` on the size of a fingerprint.
Both engines must report four missing-method errors on String, one each
on Integer, Parser::AST::Node and the nullable reply, and ten argument
errors, then exit with status 1.
The ordinary `compare-self` run still checks the original full checkout.
The focused run does not cover every inline change in the generator.

The `inline` stage checks a Ruby source with `check "lib", inline: true`
and a `#: (Integer) -> String` method comment. The input has no separate
signature file. Six method cases cover a valid call, incorrect return and argument
types separately and together, an unknown type and malformed RBS.
The stage also runs the valid file and each isolated type mismatch directly
with ZRuby. These runs check enforcement independently of Steep's static
diagnostics. The combined case checks both diagnostics with Steep and
makes no assumption about which error ZRuby would report first.

Six collection cases cover valid stores, four independent type mismatches,
a nested hash, two mutations through an array and a record array. Steep reports all four mismatches in
one run. The ZRuby probes isolate each invalid store in its own process
to check array elements, hash keys, hash values and a union element type.

The record case checks two invalid appends to an annotated array.
The [notification probe](notification_contract.rb) in stage 26 separately
passes existing arrays to Check#print_typecheck_result. A nonempty error
list makes the driver return before reading any notification. Each process
first sends a valid array to confirm that it reaches the method body.

| Invalid input | Steep static check on append | ZRuby append | ZRuby method entry |
| --- | --- | --- | --- |
| Integer instead of array | N/A | N/A | TypeError |
| Integer element | ArgumentTypeMismatch | TypeError | Accepted |
| Integer URI in a hash | ArgumentTypeMismatch | Accepted | Accepted |

These observations are for the patched 8e0a0dc build. The append case
uses a smaller record with integer diagnostics to run without protocol
dependencies. The tests require rejection of a non-array argument and a
non-hash store. They report whether deeper checks occur so future support
for them can be detected.

The nested case illustrates a difference between checking and execution.

```ruby
items = [] #: Array[Hash[Symbol, String]]
items << {message: 42}
```

Steep on both engines reports `Ruby::ArgumentTypeMismatch` on line 2.
The patched 8e0a0dc ZRuby build ran this file directly with exit 0.
Assigning the same integer to a directly annotated `Hash[Symbol, String]`
raised a fatal type error. The nested test asserts only the Steep result
so that deeper runtime checks can be added independently.

For a later mutation, bind the hash itself when creating it.

```ruby
items = [] #: Array[Hash[Symbol, String]]
row = {message: "ok"} #: Hash[Symbol, String]
items << row
items.fetch(0)[:message] = 42
```

Steep reports the same argument error on line 4 with or without the
comment on line 2. On the patched 8e0a0dc build, direct execution failed
on line 4 only with the comment. The test requires that failure for the
explicitly typed hash. It does not require the other version to pass.

At that revision the [RBS reader](https://github.com/tenderlove/zruby/blob/8e0a0dc/src/frontend/rbs.zig#L733-L749)
uses the class name for each direct type argument without descending into
its arguments. The [array store](https://github.com/tenderlove/zruby/blob/8e0a0dc/src/array.zig#L479-L484)
therefore checks that the value is a hash. The [runtime check](https://github.com/tenderlove/zruby/blob/8e0a0dc/src/shape.zig#L1237-L1239)
has no nested key or value types to apply to that hash.

The `inline`, `severity` and `groups` stages share a [runner](../test/check_project.rb)
that checks the output level, file, line, columns and diagnostic code against
expected values before comparing the full GitHub Actions output.

The [severity stage](../test/severity.rb) assigns a different level to each
of four diagnostics. The default threshold includes warnings. With only
warning, information and hint diagnostics, `--severity-level=error` exits
successfully. Adding an error makes all four thresholds exit 1. GitHub
output maps both information and hint to `notice`, so the test also checks
their distinct codes and ranges. DriverHelper#keep_diagnostic? takes the
same record as the diagnostic printer. Project targets and groups share
the diagnostics template mapping classes to optional severity levels.

The `groups` stage uses a fresh copy of the same project layout as stage
22. It adds a bad method call to the tasks target and an unknown type to
the app.sub signatures. Eight checks compare diagnostics, stderr and exit
status. For example, `--group=app` reports just the formatter error while
`--group=app.*` also reports the subgroup signature error. Combining
`--group=tasks` with `--validate=project` includes the subgroup signature
error without checking the app's Ruby files. Only the random success
emoji is normalized. The raw streams stay in the output directory.

The `checkfile` stage sends multiple JSON lines to `checkfile --stdin`.
It overwrites one input twice, introduces an unsaved Ruby file and changes
a method return type from Integer to String in memory. A malformed signature
tests the fallback to the on-disk type. The runner compares whole output
lines against CRuby with one worker, allowing only file order to vary.
It checks for exit 0 and empty stderr even when diagnostics are present,
and verifies that the edits stay off disk.

The `files` stage compares separate disposable project trees after running
each engine. It checks that `init` refuses to replace an existing Steepfile
(exit 1) until given `--force`, including a path with spaces and Japanese
characters. The deprecated `vendor --clean` must leave that file intact.
It also checks binstub creation, skip, overwrite, and custom output and root
paths. Both generated scripts must be executable.

The `cli` stage drives the annotated executable from upstream CLI and
checkfile tests. Use `REFERENCE=1 steep/verify cli` for the corresponding
CRuby run. The `options` and `expectations` stages compare both engines
directly, including exit codes. The generator records the source line
for each generated line under `26/origins`. The options comparison uses
these maps to account for inserted annotations in exception backtraces.
It keeps the raw streams alongside the normalized output. The expectations
comparison includes a Unicode filename, stdin overlays, stale diagnostics
and seven warning ranges for deprecated RBS names. The alias fixture
exercises current RBS resolution independently of the upstream skip.

The upstream CLI suite includes 48 CLI tests and 11 checkfile tests.
The three binstub tests run in the bundle stage. Watch and query tests
poll for changes, so their assertion totals depend on the number of
polls. Use pass, failure, error and skip counts for those comparisons.
Run `steep/verify annotated daemon` under a supervisor that reaps orphaned
processes. With Steep 212eb6f, all 14 daemon tests passed on CRuby
and on the 130-file ZRuby overlay, with 75 assertions per engine.
The separate query stage passed all 11 tests on both engines.
The 59 CLI and checkfile tests also passed on both engines using the
earlier 125-file overlay on ZRuby.

The CLI, smoke and self-check stages use `26/cli`. The self-check
runs the annotated checker on the original Steep checkout. Its
Steepfile passes a String to collection_config and absolute_path,
so both generated methods accept String or Pathname. Anonymous rest
parameters can have nil names. Block destructuring can pass an AST
node to the annotation lookup before extracting the variable name.
Group path enumeration allows an explicit false value for
`include_sub_groups` when iterating a group.

Run `steep/verify annotated core:subtyping_stats` to check one suite.
Multiple `core:SUITE` arguments share the same generated unit tree.
Suite names come from [core-suites](../test/core-suites).

At stage 22 and above, Target and Group share the same path checks across
CLI and unit runs. Source, inline source and signature selection accept
both String and Pathname, matching the inputs of Pattern#=~. Pattern
converts strings before calling its narrower match and ignore methods.
The minimal tests check both representations and run an invalid integer
in a separate ZRuby process to verify the path contract.

Core tests use a separate copy under `26/unit`. Several upstream tests
pass partial objects that violate production signatures. The generator
in [unit.rb](unit.rb) adjusts only annotation comments in 8 of the 130 files in this copy.
Examples include missing worker streams and progress reporters,
a nil typing context, symbol keys for AST nodes,
and a missing node when consuming parameters from `foo()`. A missing annotation
stops generation. Passing this stage establishes test parity with
those allowances. It does not establish that every test double meets
the CLI contracts. Unit and self-check entry points verify that the
generated files are loaded, except for the CLI entry point in tests
that do not require it.

On Steep 212eb6f the annotated core run matched CRuby for 1,213 tests
and 5,427 assertions across 54 full suites and [27 MasterTest cases](../test/core-master).
The pinned `project_test.rb` has no test methods and is excluded from
the suite count. Run `core:steepfile` and `core:pattern` for path selection.
The `lsp_formatter` suite exercises the diagnostic formatter used by
`steep check`, including severity and related source locations with and
without a base directory. It runs without starting a language server.

Both engines skipped `ValidationTest#test_validate__deprecated__type_name`
for changed RBS alias resolution. The runner expects precisely this skip
when running the validation suite and none elsewhere. A shared unexpected
skip fails even if the two engines agree on all individual results.
The annotated CLI and CRuby both completed the full self-check with no
type errors and matching normalized diagnostics and logs.

### Replaying a worker failure

When a worker exits early, the CLI can hide the original exception.
Run the same project through TypeCheckService in the foreground to see
the offending annotation and backtrace. Use an absolute path for `out`.

```sh
lab=$PWD
(
  cd .work/steep/smoke/block_given || exit 1
  LAB_TYPED_DIR="$out/26/cli" LAB_SCRIPT="$lab/steep/minimal/replay.rb" "$lab/steep/run"
)
```

This probe prints Ruby diagnostic codes before CLI filtering. It skips
worker scheduling, signature validation and expectation matching. Use
the smoke runner for the actual comparison.

The smoke cases exposed three inputs where Steep passes nil through
a narrower upstream signature. Generated annotations allow a missing
name for anonymous block parameters, an unresolved class or module
name in `implement_module`, and `TypeEnv[nil]` for a call without an
explicit receiver. The last lookup returns nil.

## Annotation generation

The generator also handles Class.new and Struct.new blocks assigned
to constants, and module functions. It uses local String signatures
for missing inspect and method name formatting declarations, nil for
the unused Typing#contexts reader and inherited or interface signatures
for TypeEnvBuilder commands. The generated AnnotationParser::SyntaxError
constructor and Collection#var_type allow optional keyword combinations
beyond the upstream overloads. Within one build, identical file paths
and source text reuse the annotation pass across stages.

Shape#to_s has a local String return signature. MethodType#+ takes the
signature of unify_overload, which it delegates to. Builder::Config#initialize
and Constraints#solution use signatures matching the implementation defaults
because separate overloads produce keyword warnings on this VM. This loses
the restrictions on which optional keywords must be supplied together.

Class annotations carry type parameter names only. Variance and upper
bounds remain in the upstream signatures.

To extend it, append a group to LAYERS in build.rb and exercise the new
behavior in exercise.rb. Prism locates definitions and the RBS parser
reads the matching signatures. A missing method signature stops generation.
SharedInstance uses an instance return type in isolation. TypeName#to_json
has a local signature because its gem signature is absent. The generator splits
multi-field attr_reader and attr_accessor calls so each field gets its own
annotation. The CLI tree includes 39 writable attributes in 16 files.
JobsOption declares jobs_count_modifier as a reader in RBS, so the generator
uses that type for the Ruby accessor.

Compare CRuby on original files with ZRuby on both original files and
copies with generated `#:` comments. Check stdout, exit status and empty
stderr. From stage 2 a separate process must reject an Integer passed
to the Union constructor in place of an Array. This checks one contract.
Coverage of definitions does not imply all paths, aliases, generic
arguments or instance variables are checked.

## Local timing

Stage 6 times 2,000 operations per sample after loading. Each process
discards one warmup and reports the median of seven samples, checking
the final value of each sample. These are medians across five runs
on Linux x86-64 with CRuby 3.4.6 and patched ReleaseFast ZRuby 8e0a0dc.

| Operation | CRuby | ZRuby original | ZRuby annotated |
|---|---:|---:|---:|
| Union construction | 5.76 ms | 16.94 ms | 17.23 ms |
| Record substitution | 2.84 ms | 6.00 ms | 7.27 ms |

Union timings varied enough to change the ordering of the two ZRuby
variants. Annotated substitution took longer in all five runs. These
measurements exclude CLI startup, parsing a project and full type checking.

### Subtype checks with RBS

Run `BENCH=1 steep/bin/minimal 14` to time the 15 relations from stage 13.
Each sample uses 100 independent Steep checkers with a shared interface
builder and resolved RBS environment. Each checker sees all 15 relations
in order. The timed loop includes constructing empty constraints and
checking all 1,500 verdicts. It excludes setup, parsing, construction of
the checkers and cache priming.

- Fresh means the subtype cache starts empty for each group of 15.
  Recursive checks can reuse results within a group.
- Cached repeats the same relations after one untimed pass. The harness
  verifies that all 15 entries exist in each checker before timing.

The two modes alternate order. Each process discards one warmup per mode
and reports the median of seven samples. Repeat with the ZRuby variants
in alternating order to check the effect of generated annotations.

```sh
for i in 1 2 3 4 5 6; do
  BENCH=1 REVERSE_ZRUBY=$((i % 2)) steep/bin/minimal 14
done
```

Median times across six runs on Linux x86-64 with CRuby 3.4.6 and patched
ReleaseFast ZRuby 8e0a0dc, per 1,500 checks.

| Subtype cache | CRuby | ZRuby original | ZRuby annotated |
|---|---:|---:|---:|
| Fresh | 73.91 ms | 163.82 ms | 162.15 ms |
| Cached | 10.11 ms | 20.35 ms | 21.23 ms |

Each column gives an independent median. Within each run, dividing the
annotated time by the original ZRuby time gave median ratios of 1.008
(fresh) and 1.067 (cached). The annotated variant was faster in three
fresh runs and one cached run. These small samples give no clear evidence
of a speedup from annotations. This workload reuses parsed types and
cannot predict the time for a full project check.
