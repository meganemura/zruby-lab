# Compare the raw formatter output with the two pinned replay fixtures.
# Expectations mode alone cannot detect duplicate diagnostics.
require "yaml"

project, fixture, output = ARGV
name = File.basename(project)
count, files = {
  "diagnostics-ruby-unsat" => [2, 1],
  "enumerator" => [5, 2]
}.fetch(name)

expected = YAML.safe_load_file(fixture).flat_map do |entry|
  file = entry.fetch("file")
  entry.fetch("diagnostics").flat_map do |diagnostic|
    range = diagnostic.fetch("range")
    first = range.fetch("start")
    last = range.fetch("end")
    code = diagnostic.fetch("code")
    message = diagnostic.fetch("message").gsub("\n", "%0A")
    line = "::#{diagnostic.fetch("severity").downcase} file=#{file}," \
           "line=#{first.fetch("line")},endLine=#{last.fetch("line")}," \
           "col=#{first.fetch("character")},endColumn=#{last.fetch("character")}::[#{code}] #{message}"
    copies = name == "enumerator" && code == "Ruby::UnsatisfiableConstraint" ? 2 : 1
    [line] * copies
  end
end

lines = File.readlines(output, chomp: true)
actual = lines.grep(/\A::/)
abort "Unexpected diagnostics in #{output}" unless actual.size == count && actual.sort == expected.sort
summary = "Detected #{count} problems from #{files} #{files == 1 ? 'file' : 'files'}"
abort "Unexpected summary in #{output}" unless lines.last == summary
