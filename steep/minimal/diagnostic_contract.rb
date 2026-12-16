require "steep"

klass = Steep::Expectations::Diagnostic
data = {
  range: {start: {line: 0, character: 1}, end: {line: 2, character: 3}},
  severity: 2, code: "Example", message: "warning"
}
diagnostic = klass.from_lsp(data)
raise "Protocol round trip failed" unless diagnostic.to_lsp == data
saved = diagnostic.to_hash
raise "Wrong YAML line" unless saved.dig("range", "start", "line") == 1
raise "YAML round trip failed" unless klass.from_hash(saved) == diagnostic
raise "Wrong sort key" unless diagnostic.sort_key == [0, 1, 2, 3, "Example", :warning, "warning"]

# The generated signature must reject this before the method calls dig.
klass.from_hash(42)
