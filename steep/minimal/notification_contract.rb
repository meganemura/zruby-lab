require "steep"

project = Steep::Project.new(steepfile_path: Pathname.pwd + "Steepfile")
driver = Steep::Drivers::Check.new(stdout: $stdout, stderr: $stderr)
# This branch returns 1 without reading the notifications. Any rejection
# must come from the generated method contract before the body runs.
check = lambda do |input|
  result = driver.send(:print_typecheck_result, project: project,
                       diagnostic_notifications: input, error_messages: ["probe"])
  raise "Unexpected driver result" unless result == 1
end
check.call([{uri: "file:///example.rb", diagnostics: []}])
check.call({"array" => 42, "element" => [42], "uri" => [{uri: 42, diagnostics: []}]}.fetch(ARGV.fetch(0)))
