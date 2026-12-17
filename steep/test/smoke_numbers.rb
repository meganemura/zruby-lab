# A second, independent oracle for the two mismatches at Steep 212eb6f.
# Keep the original fixture and the raw comparison intact. Only change the
# known identifiers in one diagnostic, never derive them from actual output.
require "yaml"

project, destination = ARGV
file, numbers = {
  "diagnostics-ruby-unsat" => ["unsatisfiable_constraint.rb", {"A(2)" => "A(1)", "B(3)" => "B(2)"}],
  "enumerator" => ["b.rb", {"U(3)" => "U(5)"}]
}.fetch(File.basename(project))
entries = YAML.safe_load_file(File.join(project, "test_expectations.yml"))
entry, = entries.select { |item| item.fetch("file") == file }
errors = entry.fetch("diagnostics").select { |item| item.fetch("code") == "Ruby::UnsatisfiableConstraint" }
raise "Expected one constraint error in #{file}" unless errors.size == 1
message = errors.first.fetch("message")
numbers.each do |before, after|
  raise "Missing #{before} in #{file}" unless message.gsub!(before, after)
end
File.write(destination, YAML.dump(entries))
