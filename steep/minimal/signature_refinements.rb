# Keep generation and the disposable static check on the same signatures.
require_relative "construction_signatures"
require_relative "database_signatures"
require_relative "fingerprint_signatures"
require_relative "master_signatures"
require_relative "progress_signatures"
require_relative "subtyping_signatures"
require_relative "printer_signatures"

module SignatureRefinements
  OUTPUTS = %w[subtyping/stats drivers/init drivers/vendor drivers/diagnostic_printer
               drivers/diagnostic_printer/base_formatter].freeze
  PATH_CHECKS = %w[project/target project/group].freeze
  STREAMS = %w[IO ::StringIO].freeze
  LOG_OUTPUTS = (STREAMS + ["String"]).freeze
  # Location's child key parameters are contravariant. These consumers
  # require no particular keys and can still query an arbitrary Symbol.
  LOCATIONS = %w[annotation_parser ast/ignore ast/node/type_application ast/node/type_assertion
                 diagnostic/ruby diagnostic/signature located_value server/rbs_entry_builder
                 signature/validator].freeze
  FILES = (LOCATIONS + %w[index/source_index subtyping/check subtyping/result subtyping/stats drivers/init drivers/vendor drivers/check drivers/utils/driver_helper expectations diagnostic/lsp_formatter] +
           SubtypingSignatures::EQUALITY + PrinterSignatures::FILES + PATH_CHECKS +
           %w[server/work_done_progress server/master server/base_worker server/type_check_worker daemon/server drivers/query server/worker_process server/command_socket equatable source server/signature_change_detector server/custom_methods server/type_check_database typing type_construction tagged_logging type_inference/send_args]).map { |name| "steep/#{name}" }.push("steep").freeze

  # ZRuby 8e0a0dc can check only one named class in each argument union.
  def self.expand_streams(types, count: 1)
    union = STREAMS.join(" | ")
    count.times do
      types.replace(types.flat_map do |type|
        raise "Missing output union in #{type}" unless type.include?(union)
        STREAMS.map { |stream| type.sub(union, stream) }
      end)
    end
  end

  QUERY_PARAMS = [
    "{ textDocument: { uri: String }, position: #{PrinterSignatures::POSITION} }",
    "Server::CustomMethods::Query__Definition::params",
    "Server::CustomMethods::Query__Diagnostics::params"
  ].freeze

  def self.source(path, ruby)
    return ProgressSignatures.annotate(ruby) if path == "steep/server/work_done_progress"
    return MasterSignatures.annotate(ruby) if path == "steep/server/master"
    if path == "steep/server/base_worker"
      # After respond_to?(:id), widen Job to its bound before asserting
      # the reader. Steep cannot resolve Job in an inline assertion here.
      return ruby.sub("(id = job.id)", "(id = (\n                    (job #: Object\n                    ) #: Object & _Identified\n                  ).id)")
    end
    if path == "steep/server/type_check_worker"
      ruby = ruby.sub("Array[LanguageServer::Protocol::Interface::Diagnostic::json]?", "#{DatabaseSignatures::DIAGNOSTICS}?")
      return ruby.sub("input = request[:params][:content]", "files = request[:params] #: CustomMethods::FileLoad::params\n          input = files[:content]")
                 .sub("enqueue_typecheck_job(request[:id], params)", "id = request[:id] #: String\n          enqueue_typecheck_job(id, params)")
    end
    if path == "steep/daemon/server"
      return ruby.sub("params = request[:params]", "params = request[:params] #: ::Steep::Server::CustomMethods::TypeCheck::params")
    end
    if path == "steep/drivers/query"
      params = QUERY_PARAMS.each
      ruby = ruby.gsub(/^( +)request = \{/) do |line|
        "#{$1}# @type var request: { id: String, method: String, params: #{params.next} }\n#{line}"
      end
      return ruby.sub("result = nil #: untyped", "result = nil #: ::Steep::Server::WorkerProcess::decoded")
                 .sub("#: Array[{ uri: String, diagnostics: Array[untyped]? }]?", "#: Server::CustomMethods::Query__Diagnostics::result?")
    end
    if path == "steep/equatable"
      return ruby.sub("other.instance_variable_get", "(other #: ::Object\n          ).instance_variable_get")
    end
    if SubtypingSignatures::CLASS_GUARDS.include?(path.delete_prefix("steep/"))
      # Only narrow field reads on the right of the exact-class guard.
      return ruby.gsub(/other\.class == self\.class &&(?:\n +other\.[^\n]+)+/) do |comparison|
        comparison.gsub(/^( +)other\./) { "#{$1}(other #: instance\n#{$1})." }
      end
    end
    return DatabaseSignatures.annotate(ruby) if path == "steep/server/type_check_database"
    return ConstructionSignatures.adapt(ruby) if path == "steep/type_construction"
    PrinterSignatures.annotate(path, ruby)
  end

  def self.read(path, signature)
    return File.read(File.join(__dir__, "sig/source_index.rbs")) if path == "steep/index/source_index"

    content = File.read(signature)
    if %w[rbs/namespace rbs/type_name].include?(path)
      return content.sub("def ==: (untyped other)", "def ==: (::Steep::_TypePredicate other)")
    end
    if path == "steep"
      return content.sub("(IO output,", "(IO | ::StringIO output,")
                    .sub("self.log_output: IO | String", "self.log_output: IO | ::StringIO | String")
    end
    name = path.delete_prefix("steep/")
    return ProgressSignatures.refine(content) if name == "server/work_done_progress"
    return MasterSignatures.refine(content) if name == "server/master"
    return FingerprintSignatures.refine(content) if name == "server/signature_change_detector"
    return DatabaseSignatures.messages(content) if name == "server/custom_methods"
    return DatabaseSignatures.refine(content) if name == "server/type_check_database"
    return ConstructionSignatures.refine(content) if name == "type_construction"
    if LOCATIONS.include?(name)
      content = content.gsub("Location[untyped, untyped]", "Location[bot, bot]")
    end
    case name
    when "project/target"
      content.gsub!("code_diagnostics_config: untyped", "code_diagnostics_config: ::Steep::Diagnostic::Ruby::template")
    when "services/content_change"
      edit = "{ text: String, ?range: #{PrinterSignatures::RANGE}?, ?rangeLength: Integer }"
      content.sub!("def self.from_lsp: (Array[untyped])", "def self.from_lsp: (Array[#{edit}])")
    when "server/base_worker"
      content.sub!("class BaseWorker\n", "class BaseWorker[Job < Object = Object]\n      interface _Identified\n        def id: () -> (String | Integer)?\n      end\n")
      content.sub!("def <<: (A) -> A", "def <<: (A) -> void")
      content.sub!("_Queue[untyped]", "_Queue[Job]")
      content.sub!("(untyped job)", "(Job job)")
      content.sub!("(untyped request)", "(Hash[Symbol, top] request)")
    when "server/type_check_worker"
      content.sub!("Array[LSPDiagnostic::json]", DatabaseSignatures::DIAGNOSTICS)
      content.sub!("< BaseWorker", "< BaseWorker[TypeCheckWorker::job]")
      content.sub!("(untyped request)", "(Hash[Symbol, top] request)")
    when "daemon/server"
      message = "Hash[Symbol, ::Steep::Server::WorkerProcess::decoded]"
      content.sub!("Hash[Symbol, untyped] params", "::Steep::Server::CustomMethods::TypeCheck::params params")
      content.sub!("Array[Hash[Symbol, untyped]]", "Array[{ uri: String, type: Integer? }]")
      content.gsub!("Hash[Symbol, untyped]", message)
      content.sub!(") -> untyped", ") -> #{message}?")
    when "drivers/query"
      content.sub!("(Hash[Symbol, untyped] request) -> untyped",
                   "({ id: String, method: String, params: #{QUERY_PARAMS.join(" | ")} } request) -> Server::WorkerProcess::decoded")
    when "server/worker_process"
      content.sub!("      def <<: (untyped message)", <<~RBS.lines.map { |line| "      #{line}" }.join.chomp)
        type decoded = nil | bool | Integer | Float | String | Array[decoded] | Hash[Symbol, decoded]
        def <<: (Hash[Symbol, top] message)
      RBS
      content.sub!("def read: () { (untyped)", "def read: () { (decoded)")
    when "server/command_socket"
      content.sub!("def write: (untyped message)", "def write: (Hash[Symbol, top] message)")
    when "equatable"
      content.gsub!("(untyped other)", "(::Steep::_ClassReader other)")
    when "source"
      content.sub!("def string_value: (untyped token) -> untyped", "def string_value: ([String, ::Parser::Source::Range] token) -> String")
    when "typing"
      content.sub!("  class Typing\n", "  class Typing\n    interface _DumpWriter\n      def puts: (String) -> void\n    end\n")
      content.sub!("def dump: (untyped io) -> untyped", "def dump: (_DumpWriter io) -> void")
      content.sub!("def self.summary: (untyped node)", "def self.summary: (Parser::AST::Node node)")
    when "located_value"
      content.sub!("def ==: (untyped)", "def ==: (::Steep::_TypePredicate other)")
    when "ast/types/tuple", "ast/types/union"
      # The copy drops its location. No operation is performed on the argument.
      content.sub!("def with_location: (untyped)", "def with_location: (top)")
    when "ast/types/var"
      content.sub!("?location: untyped?", "?location: top")
    when "diagnostic/ruby"
      content.sub!("def self.const_missing: (Symbol name) -> untyped", "def self.const_missing: (Symbol name) -> singleton(Base)")
    end
    if name == "drivers/vendor"
      content = content.gsub(/(std(?:out|err|in)): untyped/, '\1: IO')
                       .sub("vendor_dir: untyped", "vendor_dir: Pathname?")
                       .sub("clean_before: untyped", "clean_before: bool")
    end
    content = content.gsub(/\bIO\b/, "(IO | ::StringIO)") if OUTPUTS.include?(name)
    if name == "type_inference/send_args"
      pair = "[Parser::AST::Node, AST::Types::t]"
      content.gsub("pairs: Array[untyped]", "pairs: Array[#{pair}]")
             .sub("def []: (Integer index) -> untyped", "def []: (Integer index) -> #{pair}?")
    elsif PATH_CHECKS.include?(name)
      # Group delegates to Pattern#=~, which converts strings to Pathname.
      %w[source signature inline_source].each do |kind|
        method = "def possible_#{kind}_file?:"
        changed = content.sub!("#{method} (Pathname path)", "#{method} (Pathname | String path)")
        raise "Missing #{method} in #{path}" unless changed
      end
      content
    elsif name == "drivers/utils/driver_helper"
      message = "Hash[Symbol, top]"
      decoded = "::Steep::Server::WorkerProcess::decoded"
      content.sub("untyped diagnostic, severity_level:", "#{PrinterSignatures::DIAGNOSTIC} diagnostic, severity_level:")
             .sub("DEFAULT_CLI_LSP_INITIALIZE_PARAMS: Hash[Symbol, untyped]", "DEFAULT_CLI_LSP_INITIALIZE_PARAMS: ::Steep::Server::Master::startup_options")
             .sub("unknown_responses: unknown_message_action) -> untyped", "unknown_responses: unknown_message_action) -> #{message}?")
             .sub("?{ (untyped message) -> void } -> untyped", "?{ (#{message} message) -> void } -> #{message}?")
             .sub("{ (untyped) -> bool } -> untyped", "{ (#{decoded}) -> bool } -> #{decoded}")
    elsif name == "drivers/check"
      content.gsub("notifications: Array[untyped]", "notifications: #{PrinterSignatures::NOTIFICATIONS}")
    elsif name == "expectations"
      content.sub("def to_lsp: () -> Hash[Symbol, untyped]", "def to_lsp: () -> #{PrinterSignatures::DIAGNOSTIC}")
    elsif name == "diagnostic/lsp_formatter"
      content.sub("-> LSPDiagnostic::json?", "-> #{PrinterSignatures::DIAGNOSTIC}?")
    elsif PrinterSignatures::FILES.include?(name)
      PrinterSignatures.refine(content)
    else
      SubtypingSignatures.refine(path, content)
    end
  end
end
