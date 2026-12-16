require "yaml"
require "rbs"

raise "YAML" unless YAML.safe_load("x: 1") == {"x" => 1}
raise "YAML document marker" unless YAML.dump(["x"]) == "---\n- x\n"
parser = RBS::Parser
_, _, declarations = parser.parse_signature("class Example\nend\n")
raise "signature" unless declarations.map { |d| d.name.to_s } == ["Example"]
raise "type" unless parser.parse_type("String").to_s == "String"
raise "method" unless parser.parse_method_type("(Integer) -> String").to_s == "(Integer) -> String"
begin
  parser.parse_type("Array[")
  raise "expected a syntax error"
rescue RBS::ParsingError
  puts "YAML and RBS OK"
end
