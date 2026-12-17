require_relative "check_project"

runner = CheckProject.new("severity")
FileUtils.mkdir_p("#{runner.project}/lib")
File.write("#{runner.project}/Steepfile", <<~STEEP)
  target :app do
    check "lib"
    configure_code_diagnostics do |config|
      config[Steep::Diagnostic::Ruby::NoMethod] = :warning
      config[Steep::Diagnostic::Ruby::UnresolvedOverloading] = :information
      config[Steep::Diagnostic::Ruby::IncompatibleAssignment] = :hint
      config[Steep::Diagnostic::Ruby::UnknownConstant] = :error
    end
  end
STEEP

path = "lib/sample.rb"
file = File.join(runner.project, path)
File.write(file, <<~SOURCE)
  1.missing
  1 + "x"
  # @type var value: Integer
  value = "bad"
SOURCE

warning = [path, 1, 2, 9, "Ruby::NoMethod", :warning]
info = [path, 2, 0, 7, "Ruby::UnresolvedOverloading", :notice]
hint = [path, 4, 0, 13, "Ruby::IncompatibleAssignment", :notice]
error = [path, 5, 0, 15, "Ruby::UnknownConstant"]
runner.compare(:default, [warning])
runner.compare(:filtered, [], "--severity-level=error")

File.open(file, "a") { |f| f.puts "UnknownConstant" }
runner.compare(:error, [error], "--severity-level=error")
runner.compare(:warning, [warning, error], "--severity-level=warning")
runner.compare(:information, [warning, info, error], "--severity-level=information")
runner.compare(:hint, [warning, info, hint, error], "--severity-level=hint")
