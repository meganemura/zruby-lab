require "open3"
require_relative "query_fixture"

dir = File.expand_path(ARGV.fetch(0))
lab = File.expand_path("../..", __dir__)
runner = "#{lab}/steep/run"
typed = {"LAB_TYPED_DIR" => "#{dir}/cli"}
{
  "index_contract" => ["index_contract.rb", "Parser::AST::Node"],
  "construction_contract" => ["Steep::TypeConstruction#masgn_lhs?", "Parser::AST::Node"],
  "cli_contract" => ["Steep::CLI#initialize", "Array"],
  "output_contract" => ["Steep::Drivers::DiagnosticPrinter#initialize", "IO"],
  "vendor_contract" => ["vendor_contract.rb", "Pathname | nil"],
  "log_contract" => ["Steep.log_output=", "IO"],
  "worker_contract" => ["Steep::Server::WorkerProcess#<<", "Hash"],
  "diagnostic_contract" => ["Steep::Expectations::Diagnostic.from_hash", "Hash"]
}.each do |script, (location, type)|
  probe = typed.merge("LAB_SCRIPT" => "#{__dir__}/#{script}.rb")
  out, err, status = Open3.capture3(probe, runner)
  unless status.exitstatus == 1 && err.include?(location) && err.include?("expected #{type}, got Integer (TypeError)")
    abort "#{script} failed #{status.inspect} #{err}"
  end
  puts out unless out.empty?
end

# Record the depth of method checks without requiring shallow checks forever.
probe = typed.merge("LAB_SCRIPT" => "#{__dir__}/notification_contract.rb")
{"array" => "Array", "element" => "Hash", "uri" => "String"}.each do |part, type|
  out, err, status = Open3.capture3(probe, runner, part)
  calls = out.scan("Unexpected error reported").size
  if status.exitstatus == 1 && calls == 1 && err.include?("Steep::Drivers::Check#print_typecheck_result") &&
     err.include?("expected #{type}, got Integer (TypeError)")
    puts "Rejected invalid notification #{part}"
  elsif part != "array" && status.success? && calls == 2 && err.empty?
    puts "Accepted invalid notification #{part}"
  else
    abort "Unexpected notification #{part} result: #{status} #{out} #{err}"
  end
end

commands = {
  cruby: ["ruby", "-I#{lab}/.work/steep/lib", "#{lab}/.work/steep/exe/steep"],
  zruby: [runner],
  typed: [runner]
}
run_probe = lambda do |engine, script, **options|
  path = File.join(__dir__, script)
  env = {"LAB_TYPED_DIR" => engine == :typed ? typed.fetch("LAB_TYPED_DIR") : nil, "LAB_SCRIPT" => path}
  cmd = commands.fetch(engine)
  args = engine == :cruby ? [*cmd[0...-1], path] : cmd
  Open3.capture3(env, *args, **options)
end

%w[database_probe.rb fingerprint_probe.rb source_probe.rb transport_probe.rb worker_probe.rb].each do |script|
  commands.each_key do |engine|
    out, err, status = run_probe.call(engine, script)
    abort "#{engine} #{script} failed: #{status} #{out} #{err}" unless status.success? && out.empty? && err.empty?
  end
  puts "#{script} matched"
end

# Removed diagnostic names warn on each lookup and reuse the same class.
warnings = commands.keys.map do |engine|
  out, err, status = run_probe.call(engine, "diagnostic_name.rb")
  unless status.success? && out.empty? && err.lines.size == 2 && err.lines.all? { |line| line.include?("has been removed") }
    abort "#{engine} diagnostic name failed: #{status} #{out} #{err}"
  end
  err
end
raise "Diagnostic warnings differ" unless warnings.uniq.size == 1
puts "Diagnostic names and warnings matched"

# Exercise successful resolution, a missing @implements target and recovery.
expected_trace = <<~TRACE
  name Example => ::Example
  method answer => Steep::AST::Types::Name::Instance
  []
  name MissingEntry => nil
  method answer => Steep::AST::Types::Name::Instance
  [Steep::Diagnostic::Ruby::MethodDefinitionInUndeclaredModule]
  name Example => ::Example
  method answer => Steep::AST::Types::Name::Instance
  [Steep::Diagnostic::Ruby::MethodBodyTypeMismatch]
TRACE
logs = commands.keys.map do |engine|
  out, err, status = run_probe.call(engine, "resolution_probe.rb", chdir: "#{lab}/steep/test/fixture")
  unless status.success? && out == expected_trace && err.lines.size == 1 &&
         err.include?("Unknown class name given to @implements: MissingEntry")
    abort "#{engine} resolution failed: #{status} #{out} #{err}"
  end
  err.sub(/\A[0-9:. -]+: ERROR: /, "ERROR: ")
end
raise "Resolution logs differ" unless logs.uniq.size == 1
puts "Method receiver and name resolution matched"

commands.each do |engine, command|
  QueryFixture.run(command, engine == :typed ? typed : {"LAB_TYPED_DIR" => nil})
  puts "#{engine} query requests and JSONL matched"
end

subset = File.read("#{dir}/typed.out")
[
  ["code", 1, 1, "lib/formatter.rb"],
  ["github", 1, 1, "lib/formatter.rb"],
  ["code", 1, 0, "lib/sub/good.rb"],
  ["code", 2, 1, "lib/formatter.rb", "lib/sub/good.rb"]
].each do |style, jobs, expected, *files|
  outputs = commands.map do |engine, cmd|
    env = engine == :typed ? typed : {"LAB_TYPED_DIR" => nil}
    out, err, status = Open3.capture3(env, "timeout", ENV.fetch("TIMEOUT", "300"), *cmd,
                                     "check", "-j#{jobs}", "--format=#{style}", *files, chdir: "#{dir}/project")
    label = "#{engine}-#{style}-j#{jobs}-#{File.basename(files.first)}"
    File.write("#{dir}/#{label}.stdout", out)
    File.write("#{dir}/#{label}.stderr", err)
    File.write("#{dir}/#{label}.status", "#{status.exitstatus}\n")
    abort "#{label} failed (#{status.inspect}) #{err}" unless status.exitstatus == expected && err.empty?
    if jobs > 1
      # Both files must finish. Only the order of the progress marks varies.
      raise label unless out.sub!(/\A# Type checking files:\n\n(?:F\.|\.F)\n/, "# Type checking files:\n\n.F\n")
    end
    if expected.zero?
      # Steep picks a random drink for each successful run.
      raise label unless out.sub!(/^No type error detected\. [🫖🍵🧋🧉]$/, "No type error detected.")
    else
      body = out.split("\n\n", 3).fetch(2).delete_suffix("Detected 1 problem from 1 file\n").rstrip
      raise label unless body.include?("Ruby::MethodBodyTypeMismatch") && subset.include?(body)
    end
    out
  end
  raise "#{files.join(" ")} #{style} -j#{jobs} output differs" unless outputs.uniq.size == 1
  puts "#{files.join(" ")} #{style} -j#{jobs} exit #{expected}"
end
