# Upstream tests construct partial objects that production callers do not.
# Keep these fixture contracts in a separate tree from the CLI under test.
require "fileutils"
source, dest = ARGV
FileUtils.cp_r("#{source}/.", dest)

def adjust(root, path, substitutions)
  file = path == "steep" ? "#{root}/steep.rb" : "#{root}/steep/#{path}.rb"
  text = File.read(file)
  substitutions.each do |from, to|
    changed = false
    text = text.lines.map do |line|
      changed = true if line.lstrip.start_with?("#: ") && line.gsub!(from, to)
      line
    end.join
    raise "Missing annotation #{path}: #{from}" unless changed
  end
  File.write(file, text)
end

# DriverHelperTest redirects both loggers to a StringIO.
adjust(dest, "steep", {
  "IO | String" => "IO | String | StringIO",
  "(IO output," => "(IO | StringIO output,"
})
adjust(dest, "tagged_logging", {
  "*IO | String" => "*IO | StringIO | String"
})
adjust(dest, "type_inference/context", {
  "module_context: ModuleContext," => "module_context: ModuleContext?,",
  "#: ModuleContext\n" => "#: ModuleContext?\n",
  "class_name: RBS::TypeName," => "class_name: RBS::TypeName?,",
  "#: RBS::TypeName\n" => "#: RBS::TypeName?\n"
})
adjust(dest, "type_inference/method_call", {
  "#: Symbol\n" => "#: Symbol | ::Steep::InstanceMethodName\n",
  "method_name: Symbol," => "method_name: Symbol | ::Steep::InstanceMethodName,",
  "Set[MethodDecl]" => "(Set[MethodDecl] | Array[MethodDecl])"
})
adjust(dest, "typing", {
  "#: Parser::AST::Node\n" => "#: Parser::AST::Node | Symbol\n",
  "(Symbol op, node: Parser::AST::Node)" => "(Symbol op, node: Parser::AST::Node | Symbol)",
  "#: ::Steep::TypeInference::Context\n" => "#: ::Steep::TypeInference::Context?\n",
  "root_context: ::Steep::TypeInference::Context," => "root_context: ::Steep::TypeInference::Context?,",
  "(Parser::AST::Node node, AST::Types::t type, top)" => "(Parser::AST::Node? | Symbol node, AST::Types::t type, top)",
  "(node: Parser::AST::Node) -> AST::Types::t" => "(node: Parser::AST::Node | Symbol) -> AST::Types::t"
})
adjust(dest, "server/worker_process", {
  "::LanguageServer::Protocol::Transport::Io::Reader" => "::LanguageServer::Protocol::Transport::Io::Reader?",
  "::LanguageServer::Protocol::Transport::Io::Writer" => "::LanguageServer::Protocol::Transport::Io::Writer?",
  "Thread & _ProcessWaitThread" => "(Thread & _ProcessWaitThread)?"
})
%w[target group pattern].each do |name|
  adjust(dest, "project/#{name}", {"(Pathname path)" => "(Pathname | String path)"})
end
%w[subtyping/stats drivers/diagnostic_printer drivers/diagnostic_printer/base_formatter drivers/init].each do |name|
  adjust(dest, name, {/\bIO\b/ => "(IO | StringIO)"})
end
adjust(dest, "server/type_check_controller", {/WorkDoneProgress(?!\?)/ => "WorkDoneProgress?"})
adjust(dest, "project/target", {
  "#: Pattern\n" => "#: Pattern?\n",
  "_pattern: Pattern," => "_pattern: Pattern?,",
  "#: Project\n" => "#: Project?\n",
  "project: Project," => "project: Project?,"
})
adjust(dest, "type_inference/logic_type_interpreter", {
  "#: Typing\n" => "#: Typing?\n",
  "typing: Typing," => "typing: Typing?,"
})
# ArgsTest consumes positional parameters from foo() with no argument node.
adjust(dest, "type_inference/send_args", {
  "(Integer n, node: Parser::AST::Node" => "(Integer n, node: Parser::AST::Node?"
})
