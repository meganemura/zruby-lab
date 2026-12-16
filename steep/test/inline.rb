require_relative "check_project"

runner = CheckProject.new("inline")
FileUtils.mkdir_p("#{runner.project}/lib")
File.write("#{runner.project}/Steepfile", <<~STEEP)
  target :app do
    check "lib", inline: true
  end
STEEP

path = "lib/sample.rb"
file = File.join(runner.project, path)
source = <<~SOURCE
  class Sample
    #: (Integer) -> String
    def label(n)
      n.to_s
    end
  end

  Sample.new.label(1)
SOURCE

# Steep analyzes the file. Separately run the same method on ZRuby to
# check enforcement without relying on the order of multiple failures.
prefix = ENV.fetch("ZRUBY_PREFIX", File.expand_path("../../.work/zruby/zig-out", __dir__))
body = [path, 3, 6, 11, "Ruby::MethodBodyTypeMismatch"]
argument = [path, 8, 17, 22, "Ruby::ArgumentTypeMismatch"]
bad_result = source.sub("n.to_s", "n")
bad_call = source.sub("label(1)", 'label("bad")')
cases = {
  valid: [source, [], nil],
  result: [bad_result, [body], "expected String, got Integer"],
  argument: [bad_call, [argument], "expected Integer, got String"]
}
cases.each do |name, (text, errors, failure)|
  File.write(file, text)
  runner.compare(name, errors)
  stdout, stderr, status = Open3.capture3("#{prefix}/bin/zruby", file)
  if failure
    raise "#{name}: #{status} #{stderr}" unless status.exitstatus == 1 && stderr.include?("#{failure} (TypeError)")
  else
    raise "#{name}: #{status} #{stderr}" unless status.success? && stderr.empty?
  end
  raise stdout unless stdout.empty?
end

File.write(file, bad_call.sub("n.to_s", "n"))
runner.compare(:mismatch, [body, argument])

File.write(file, source.sub("String", "MissingType"))
runner.compare(:unknown, [[path, 2, 18, 29, "RBS::UnknownTypeName"]])

File.write(file, source.sub("String", "Array["))
runner.compare(:syntax, [[path, 2, 3, 24, "RBS::InlineDiagnostic"]])
