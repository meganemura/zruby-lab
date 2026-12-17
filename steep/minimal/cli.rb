require "open3"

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
