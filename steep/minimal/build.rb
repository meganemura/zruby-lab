# Assemble a fresh subset without putting the full checkout on the load path.
require "fileutils"
require_relative "prepare_project"
require_relative "signature_refinements"
$LOAD_PATH.unshift File.join(Gem::Specification.find_by_name("prism", "2.3.0").full_gem_path, "lib")
gem "rbs", "4.3.0"
require "rbs"

LAYERS = [
  %w[shared_instance helper any bot top void nil],
  %w[union],
  %w[intersection],
  %w[boolean literal var],
  %w[tuple record],
  %w[instance class self interface/substitution],
  %w[rbs/namespace rbs/type_name name],
  %w[ast/builtin],
  %w[subtyping/relation],
  %w[subtyping/result],
  %w[subtyping/stats subtyping/cache],
  %w[logic proc factory interface/shape interface/function interface/method_type interface/block interface/builder subtyping/constraints subtyping/check],
  %w[interface/type_param],
  %w[subtyping/variable_variance],
  %w[type_inference/method_params],
  %w[diagnostic/helper diagnostic/ruby],
  %w[steep/equatable type_inference/send_args],
  %w[steep/node_helper steep/type_construction type_inference/constant_env type_inference/type_env],
  %w[steep/module_helper ast/annotation steep/annotation_parser steep/source type_inference/method_call
     index/source_index type_inference/context steep/typing type_inference/logic_type_interpreter],
  %w[ast/node/type_application ast/node/type_assertion steep/annotations_helper steep/method_name ast/annotation/collection type_inference/type_env_builder],
  %w[ast/ignore source/ignore_ranges services/type_check_service],
  %w[diagnostic/result_printer2 diagnostic/lsp_formatter steep/project project/pattern project/options project/group project/target project/dsl services/file_loader],
  %w[services/content_change services/signature_service],
  %w[diagnostic/signature],
  %w[signature/validator],
  %w[steep/version steep/range_extension drivers/diagnostic_printer drivers/diagnostic_printer/base_formatter
     drivers/diagnostic_printer/code_formatter drivers/diagnostic_printer/github_actions_formatter]
]

def collect(members, scope, signatures, imports)
  members.each do |member|
    case member
    when RBS::AST::Declarations::Module, RBS::AST::Declarations::Class
      if member.is_a?(RBS::AST::Declarations::Class) && !member.type_params.empty?
        signatures[[scope + [member.name.to_s], :params]] = member.type_params.map(&:name)
      end
      collect(member.members, scope + [member.name.to_s], signatures, imports)
    when RBS::AST::Members::MethodDefinition
      signatures[[scope, member.kind, member.name]] = member.overloads.map do |overload|
        overload.method_type.map_type { |type| type.map_type_name { |name, *_| imports.resolve(name) } }.to_s
      end
    when RBS::AST::Members::AttrAccessor
      type = member.type.map_type_name { |name, *_| imports.resolve(name) }.to_s
      signatures[[scope, :accessor, member.name]] = [type]
    when RBS::AST::Members::AttrReader
      type = member.type.map_type_name { |name, *_| imports.resolve(name) }.to_s
      signatures[[scope, :reader, member.name]] = [type]
      # SendArgs implements two RBS readers with explicit methods.
      signatures[[scope, :instance, member.name]] ||= ["() -> #{type}"]
    end
  end
end

class Annotate < Prism::Visitor
  attr_reader :count

  def initialize(lines, signatures)
    @lines, @signatures = lines, signatures
    @scope = []
    @count = 0
  end

  def visit_class_node(node)
    @scope.push(node.constant_path.slice)
    if params = @signatures[[@scope, :params]]
      index = node.location.start_line - 1
      @lines[index] = " " * node.location.start_column + "#: [#{params.join(", ")}]\n" + @lines.fetch(index)
    end
    visit(node.body)
    @scope.pop
  end
  alias visit_module_node visit_class_node

  # MethodCall declares named classes with Class.new and Struct.new blocks.
  def visit_constant_write_node(node)
    value = node.value
    value = value.value if value.is_a?(Prism::LocalVariableWriteNode)
    if value.is_a?(Prism::CallNode) && value.name == :new && %w[Class Struct].include?(value.receiver&.slice) && value.block
      @scope.push(node.name.to_s)
      visit(value.block)
      @scope.pop
    else
      super
    end
  end

  def visit_singleton_class_node(node)
    raise "Expected class << self" unless node.expression.is_a?(Prism::SelfNode)
    previous = @singleton_scope
    @singleton_scope = @scope.dup
    visit(node.body)
    @singleton_scope = previous
  end

  def visit_def_node(node)
    insert(node, (node.receiver || @scope == @singleton_scope) ? :singleton : :instance, node.name)
    @count += 1
    super
  end

  def visit_call_node(node)
    if [:attr_reader, :attr_accessor].include?(node.name)
      kind = node.name == :attr_reader ? :reader : :accessor
      # Each field needs its own annotation.
      (node.location.start_line...node.location.end_line).each { |i| @lines[i] = "" }
      indent = " " * node.location.start_column
      @lines[node.location.start_line - 1] = node.arguments.arguments.map do |arg|
        name = arg.unescaped.to_sym
        # JobsOption exposes a writer in Ruby but only a reader in RBS.
        field = @scope == %w[Steep Drivers Utils JobsOption] && name == :jobs_count_modifier ? :reader : kind
        type = @signatures.fetch([@scope, field, name]).fetch(0)
        # A reader with no RBS ivar can narrow the inherited return type.
        # ZRuby treats attr_reader annotations as storage declarations.
        if name == :node && @scope.take(3) == %w[Steep Diagnostic Ruby]
          type = @signatures.fetch([%w[Steep Diagnostic Ruby Base], :reader, :node]).first
        end
        "#{indent}#: #{type}\n#{indent}#{node.name} :#{name}\n"
      end.join
    end
    super
  end

  def insert(node, kind, name)
    signatures = @signatures.fetch([@scope, kind, name]) { @signatures.fetch([@scope, :singleton_instance, name]) }
    # Use the implementation keyword defaults where overloads require different groups.
    if @scope == %w[Steep Interface Builder Config] && name == :initialize
      signatures = ["(self_type: AST::Types::t?, ?class_type: AST::Types::t?, ?instance_type: AST::Types::t?, variable_bounds: Hash[Symbol, AST::Types::t?]) -> void"]
    elsif @scope == %w[Steep Server Master] && name == :start_type_check
      # The two overloads require different keyword groups.
      signatures = ["(last_request: TypeCheckController::Request?, ?request: TypeCheckController::Request?, ?progress: WorkDoneProgress?, ?include_unchanged: bool, ?report_progress_threshold: Integer, ?needs_response: bool?) -> void"]
    elsif @scope == %w[Steep Diagnostic Signature] && name == :from_rbs_error
      # SignatureService passes nil for errors that need no type conversion.
      signatures = signatures.map { |sig| sig.sub("factory: AST::Types::Factory", "factory: AST::Types::Factory?") }
    elsif @scope == %w[Steep Project DSL LibraryOptions] && name == :library_configured?
      # No library directive leaves @library_configured unset.
      signatures = ["() -> bool?"]
    elsif @scope == %w[Steep Diagnostic Ruby MultipleAssignmentConversionError] && name == :initialize
      # Direct @node assignment shares the nullable storage declared by Base.
      signatures = signatures.map { |sig| sig.sub("node: Parser::AST::Node,", "node: Parser::AST::Node?,") }
    elsif @scope == %w[Steep Diagnostic Ruby IncompatibleArgumentForwarding] && name == :initialize
      signatures = ["(method_name: Symbol, node: Parser::AST::Node, ?params_pair: [Interface::Function::Params, Interface::Function::Params]?, ?block_pair: [Interface::Block?, Interface::Block?]?, result: Subtyping::Result::t) -> void"]
    elsif @scope == %w[Steep AST Annotation Collection] && name == :var_type
      signatures = ["(?lvar: Symbol | Parser::AST::Node | nil, ?ivar: Symbol?, ?const: RBS::TypeName?) -> Types::t?"]
    elsif @scope == %w[Steep AnnotationParser SyntaxError] && name == :initialize
      signatures = ["(source: String, location: RBS::Location[untyped, untyped], ?exn: Exception?, ?message: String?) -> void"]
    elsif @scope == %w[Steep Subtyping Constraints] && name == :solution
      signatures = ["(Check checker, ?variance: VariableVariance?, variables: Enumerable[AST::Types::variable], ?self_type: AST::Types::t?, ?instance_type: AST::Types::t?, ?class_type: AST::Types::t?, ?context: Context?) -> Interface::Substitution"]
    end
    # The standalone module has no RBS type parameter environment.
    signatures = ["() -> instance"] if @scope.last == "SharedInstance" && name == :instance
    index = node.location.start_line - 1
    indent = " " * node.location.start_column
    @lines[index] = signatures.map { |sig| "#{indent}#: #{sig}\n" }.join + @lines.fetch(index)
  end
end

# Keep just the diagnostic classes used by this stage, without the
# registry, severity configuration or unrelated diagnostic dependencies.
def selected_diagnostics(src, level)
  body = Prism.parse(src).value.statements
  %w[Steep Diagnostic Ruby].each do |name|
    body = body.body.grep(Prism::ModuleNode).find { |mod| mod.name.to_s == name }.body
  end
  names = %w[Base MethodArityMismatch MethodParameterMismatch DifferentMethodParameterKind]
  if level >= 17
    names += %w[ResultPrinter ArgumentTypeMismatch UnexpectedPositionalArgument
                InsufficientPositionalArguments UnexpectedKeywordArgument InsufficientKeywordArguments]
  end
  names += %w[UnexpectedBlockGiven RequiredBlockMissing] if level >= 20
  names += %w[MethodBodyTypeMismatch ReturnTypeMismatch UndeclaredMethodDefinition MethodDefinitionMissing
              RedundantIgnoreComment InvalidIgnoreComment] if level >= 21
  members = body.body.select do |node|
    (node.is_a?(Prism::ClassNode) || node.is_a?(Prism::ModuleNode)) && names.include?(node.name.to_s)
  end
  raise "Missing diagnostic" unless members.map { |node| node.name.to_s }.sort == names.sort
  parts = members.map { |node| "      " + node.slice }
  (["module Steep", "  module Diagnostic", "    module Ruby"] + parts + ["    end", "  end", "end"]).join("\n") + "\n"
end

def annotate(path, src, sig)
  return [src, 0] if path == "steep/version"
  content = SignatureRefinements.read(path, sig)
  # The isolated UseMap has no declarations for wildcard expansion.
  if path == "steep/drivers/utils/driver_helper"
    # Resolve the transport constants used by DriverHelper.
    content = content.sub("use LanguageServer::Protocol::Transport::Io::*", "use LanguageServer::Protocol::Transport::Io::Reader, LanguageServer::Protocol::Transport::Io::Writer")
  elsif path == "steep/server/type_check_worker"
    content = content.sub("Steep::Services::*", "Steep::Services::TypeCheckService, Steep::Services::StatsCalculator")
  end
  buffer = RBS::Buffer.new(name: sig, content: content)
  _, directives, decls = RBS::Parser.parse_signature(buffer)
  imports = RBS::Environment::UseMap.new(table: RBS::Environment::UseMap::Table.new)
  directives.grep(RBS::AST::Directives::Use).each do |use|
    use.clauses.each { |clause| imports.build_map(clause) }
  end
  signatures = {}
  collect(decls, [], signatures, imports)
  if SignatureRefinements::OUTPUTS.include?(path.delete_prefix("steep/"))
    method = path == "steep/subtyping/stats" ? :report_text : :initialize
    scope = signatures.keys.find { |key| key.last == method && key[1] == :instance }
    types = signatures.fetch(scope)
    count = {"steep/drivers/init" => 2, "steep/drivers/vendor" => 3}.fetch(path, 1)
    SignatureRefinements.expand_streams(types, count: count)
  end
  if path == "steep"
    # The RBS accessor is implemented as two explicit singleton methods.
    outputs = SignatureRefinements::LOG_OUTPUTS
    signatures[[%w[Steep], :singleton, :log_output]] = ["() -> (#{outputs.join(" | ")})"]
    signatures[[%w[Steep], :singleton, :log_output=]] = outputs.map { |type| "(#{type}) -> #{type}" }
    logger = signatures.fetch([%w[Steep], :singleton, :new_logger])
    SignatureRefinements.expand_streams(logger)
  elsif path == "steep/expectations"
    # YAML uses string keys. The formatter uses symbols and can include
    # tags, a code description and related locations in its input.
    scope = %w[Steep Expectations Diagnostic]
    yaml = "Hash[String, String | Hash[String, Hash[String, Integer]]]"
    range = "Hash[Symbol, Hash[Symbol, Integer]]"
    related = "LanguageServer::Protocol::Interface::DiagnosticRelatedInformation::json"
    input = "Hash[Symbol, String | Integer | #{range} | Hash[Symbol, String] | Array[Integer | #{related}] | nil]"
    signatures[[scope, :singleton, :from_hash]] = ["(#{yaml}) -> Diagnostic"]
    signatures[[scope, :singleton, :from_lsp]] = ["(#{input}) -> Diagnostic"]
    signatures[[scope, :instance, :to_hash]] = ["() -> #{yaml}"]
    signatures[[scope, :instance, :to_lsp]] = ["() -> Hash[Symbol, String | Integer | #{range}]"]
    signatures[[scope, :instance, :sort_key]] = ["() -> [Integer, Integer, Integer, Integer, String, Symbol, String]"]
  elsif path == "steep/tagged_logging"
    # initialize(...) forwards to Logger. Steep supplies an IO or a path.
    signatures[[%w[Steep TaggedLogging], :instance, :initialize]] = [
      "(*IO | ::StringIO | String | Numeric | nil, **String | Symbol | Integer | bool | nil | Logger::_Formatter) -> void"
    ]
  end
  # The upstream Steepfile passes the collection path as a String.
  if path == "steep/project/dsl"
    signatures[[%w[Steep Project DSL LibraryOptions], :instance, :collection_config]] = ["(Pathname | String) -> void"]
  elsif path == "steep/project"
    signatures[[%w[Steep Project], :instance, :absolute_path]] = ["(Pathname | String) -> Pathname"]
  end
  if path == "steep/server/target_group_files"
    # The enumerator passes include_sub_groups: false even for groups.
    methods = signatures.fetch([%w[Steep Server TargetGroupFiles PathEnumerator], :instance, :each_group_path])
    methods.map! { |sig| sig.sub("::Steep::Project::Group)", "::Steep::Project::Group, ?include_sub_groups: false)") }
  end
  if path == "steep/type_inference/method_params"
    # Anonymous block and rest parameters have nil names.
    params = %w[Steep TypeInference MethodParams]
    %w[BlockParameter BaseRestParameter].each do |kind|
      parameter = params + [kind]
      signatures[[parameter, :reader, :name]] = ["Symbol?"]
      signatures.fetch([parameter, :instance, :initialize]).each { |sig| sig.sub!("name: Symbol,", "name: Symbol?,") }
    end
    signatures.fetch([params, :instance, :each]).each { |sig| sig.sub!("(Symbol, AST::", "(Symbol?, AST::") }
    signatures.fetch([params, :reader, :params]).each { |sig| sig.sub!("Hash[Symbol,", "Hash[Symbol?,") }
  end
  if path == "steep/type_inference/type_env"
    # LogicTypeInterpreter looks up nil for a call with an implicit receiver.
    signatures.fetch([%w[Steep TypeInference TypeEnv], :instance, :[]]) << "(nil) -> nil"
  end
  if path == "steep/type_construction"
    # The class or module name may be unresolved.
    signatures.fetch([%w[Steep TypeConstruction], :instance, :implement_module]).each do |sig|
      sig.sub!("module_name: RBS::TypeName,", "module_name: RBS::TypeName?,")
    end
  end
  signatures[[%w[Steep Server ChangeBuffer], :reader, :mutex]] ||= ["Mutex"] if path == "steep/server/change_buffer"
  if path == "steep/server/master"
    signatures[[%w[Steep Server Master ReceiveMessageJob], :instance, :response?]] ||=
      signatures.fetch([%w[Steep Server Master MessageUtils], :instance, :response?])
  end
  # Check declares this reader without assigning @targets.
  signatures[[%w[Steep Drivers Check], :reader, :targets]] ||= ["nil"] if path == "steep/drivers/check"
  # No signature for this JSON hook in the pinned RBS gem.
  signatures[[%w[RBS TypeName], :instance, :to_json]] ||= ["(?untyped state) -> String"] if path == "rbs/type_name"
  signatures[[%w[Steep Interface Shape], :instance, :to_s]] ||= ["() -> String"] if path == "steep/interface/shape"
  signatures[[%w[Steep Interface MethodType], :instance, :+]] ||= signatures.fetch([%w[Steep Interface MethodType], :instance, :unify_overload]) if path == "steep/interface/method_type"
  signatures[[%w[Steep TypeInference Context], :instance, :inspect]] ||= ["() -> String"] if path == "steep/type_inference/context"
  signatures[[%w[Steep TypeInference TypeEnv], :instance, :inspect]] ||= ["() -> String"] if path == "steep/type_inference/type_env"
  signatures[[%w[Steep Typing], :reader, :contexts]] ||= ["nil"] if path == "steep/typing"
  if path == "steep/method_name"
    %w[InstanceMethodName SingletonMethodName].each do |name|
      signatures[[["Steep", name], :instance, :to_s]] ||= ["() -> String"]
    end
  end
  if path == "steep/type_inference/type_env_builder"
    scope = %w[Steep TypeInference TypeEnvBuilder Command]
    signatures[[scope + ["ImportLocalVariableAnnotations"], :instance, :initialize]] ||=
      signatures.fetch([scope + ["AnnotationsBase"], :instance, :initialize])
    %w[ImportLocalVariableAnnotations ImportInstanceVariableAnnotations ImportGlobalDeclarations
       ImportInstanceVariableDefinition ImportConstantAnnotations].each do |name|
      signatures[[scope + [name], :instance, :call]] ||= ["(TypeEnv) -> TypeEnv"]
    end
  end
  if path == "steep/diagnostic/ruby"
    scope = %w[Steep Diagnostic Ruby]
    %w[InvalidIgnoreComment ProcHintIgnored RBSError LibraryRBSError].each do |name|
      signatures[[scope + [name], :instance, :header_line]] ||= signatures.fetch([scope + ["Base"], :instance, :header_line])
    end
    %w[UnexpectedError LibraryRBSError].each do |name|
      signatures[[scope + [name], :instance, :detail_lines]] ||= signatures.fetch([scope + ["Base"], :instance, :detail_lines])
    end
    signatures[[scope + ["FalseAssertion"], :reader, :node]] ||= signatures.fetch([scope + ["Base"], :reader, :node])
    signatures[[scope + ["ProcHintIgnored"], :reader, :block_node]] ||= ["nil"]
    # These upstream readers have no assignment or corresponding signature.
    %i[method_name method_type].each do |reader|
      signatures[[%w[Steep Diagnostic Ruby InsufficientKeywordArguments], :reader, reader]] ||= ["nil"]
    end
  end
  lines = src.lines
  visitor = Annotate.new(lines, signatures)
  tree = Prism.parse(src)
  abort "Invalid Ruby in #{path}" unless tree.success?
  visitor.visit(tree.value)
  # Each slot still corresponds to one original source line after insertion.
  if path == "steep"
    # The generated entry point must also work with the lazy Prism overlay.
    # Keep the replacement in one chunk for the backtrace line map.
    index = lines.index(%Q{require "parser/ruby33"\n}) or raise "Unexpected parser require"
    lines[index] = <<~RUBY
      if ENV["LAB_FAST_LOAD"] == "1"
        require "parser"
        Parser.autoload :Ruby33, "parser/ruby33"
      else
        require "parser/ruby33"
      end
    RUBY
  end
  origins = lines.each_with_index.flat_map { |chunk, index| [index + 1] * chunk.lines.size } if ENV["MINIMAL_CLI"] == "1"
  [lines.join, visitor.count, origins]
end

def build(upstream, out, level, cache)
  files = LAYERS.take(level).flatten.map do |name|
    next name if name.start_with?("rbs/", "steep/")
    name.include?("/") ? "steep/#{name}" : "steep/ast/types/#{name}"
  end
  if level >= 22
    files.insert(files.index("steep/diagnostic/ruby"), files.delete("steep/diagnostic/result_printer2"))
  end
  files << files.delete("steep/type_construction") if level >= 20
  total = 0
  files.each do |path|
    if path.start_with?("rbs/")
      root = Gem.loaded_specs.fetch("rbs").full_gem_path
      sig = "#{root}/sig/#{File.basename(path).delete("_")}.rbs"
    else
      root = upstream
      sig = "#{root}/sig/#{path}.rbs"
    end
    src = File.read("#{root}/lib/#{path}.rb")
    if path == "steep/type_construction" && level < 20
      names = src.lines.find { |line| line.start_with?("    SPECIAL_LVAR_NAMES = ") } or raise
      src = "module Steep\n  class TypeConstruction\n#{names}  end\nend\n"
    end
    if path == "steep/diagnostic/lsp_formatter" && level < 26
      error = src.lines.find { |line| line.start_with?("      ERROR = ") } or raise
      src = "module Steep\n  module Diagnostic\n    class LSPFormatter\n#{error}    end\n  end\nend\n"
    end
    if path == "steep/diagnostic/ruby"
      if level < 22
        src = selected_diagnostics(src, level)
      else
        # All diagnostic subclasses in this revision inherit directly from Base.
        src = src.sub(/^      ALL = ObjectSpace.*?^      end$/m) do |registry|
          registry = registry.lines.map { |line| "  " + line }.join
          "      if RUBY_ENGINE == \"zruby\"\n        ALL = Base.subclasses\n      else\n#{registry}\n      end"
        end
      end
    end
    # A stage may select a different slice of the same file. Reuse only
    # identical inputs within this build, keeping generated files separate.
    typed, count, origins = cache[[path, src]] ||= annotate(path, src, sig)
    save_origins(out, path, origins) if level == 26 && origins
    total += count
    {"plain" => src, "typed" => typed}.each do |mode, source|
      file = "#{out}/#{mode}/#{path}.rb"
      FileUtils.mkdir_p(File.dirname(file))
      File.write(file, source)
    end
  end
  File.write("#{out}/files", files.join("\n"))
  puts "Stage #{level}: #{files.size} files, #{total} annotated method definitions"
end

def save_origins(dir, path, origins)
  file = "#{dir}/origins/#{path}.rb"
  FileUtils.mkdir_p(File.dirname(file))
  File.write(file, origins.join("\n") + "\n")
end

# Inventory standalone annotation lines, including readers and overloads.
def report_untyped(dir)
  rows = []
  root = File.join(dir, "cli")
  Dir.glob("**/*.rb", base: root).each do |path|
    File.foreach(File.join(root, path)).with_index(1) do |line, number|
      next unless line.match?(/^\s*#: .*\buntyped\b/)
      rows << [path, number, line.strip].join("\t")
    end
  end
  File.open("#{dir}/untyped.tsv", "w") { |file| file.puts(rows) }
  puts "CLI has #{rows.size} standalone annotation lines containing untyped"
end

def build_cli(upstream, dir)
  dest = File.join(dir, "cli")
  FileUtils.cp_r("#{dir}/typed/.", dest)
  extra = %w[
    tagged_logging drivers/watch
    daemon daemon/configuration daemon/server cli drivers/check drivers/utils/driver_helper path_helper located_value thread_waiter
    type_inference/block_params type_inference/multiple_assignment type_inference/case_when locator
    services/stats_calculator server/custom_methods server/work_done_progress server/delay_queue
    server/master server/change_buffer server/base_worker server/worker_process server/spawn_launcher server/fork_launcher server/worker_launcher
    server/type_check_worker server/target_group_files server/type_check_controller server/type_check_database
    server/rbs_entry_builder server/signature_change_detector server/command_socket expectations
    drivers/utils/jobs_option drivers/checkfile drivers/stats drivers/annotations drivers/print_project
    drivers/init drivers/vendor drivers/worker drivers/start_server drivers/stop_server drivers/query
  ].map { |name| "steep/#{name}" }
  extra << "steep"
  total = extra.sum do |path|
    file = "#{dest}/#{path}.rb"
    FileUtils.mkdir_p(File.dirname(file))
    # Preserve the runner’s startup and check driver patches.
    root = %w[steep steep/drivers/check].include?(path) ? ".work/overlay" : upstream
    src = File.read("#{root}/lib/#{path}.rb")
    typed, count, origins = annotate(path, src, "#{upstream}/sig/#{path}.rbs")
    save_origins(dir, path, origins)
    File.write(file, typed)
    count
  end
  report_untyped(dir)
  puts "CLI adds #{extra.size} files, #{total} annotated method definitions"
end

upstream, out, *stages = ARGV
valid = (1..LAYERS.size).map(&:to_s)
stages = valid if stages.empty?
unless (stages - valid).empty?
  warn "Expected stages 1..#{LAYERS.size}"
  exit 2
end
File.write("#{out}/stages", stages.join("\n") + "\n")
cache = {}
stages.each do |stage|
  dir = File.join(out, stage)
  build(upstream, dir, stage.to_i, cache)
  prepare_project(File.join(dir, "project")) if stage.to_i >= 22
end
build_cli(upstream, "#{out}/26") if ENV["MINIMAL_CLI"] == "1" && stages.include?("26")
