require "parser/ruby33"
require "prism"

["🫖", "漢字", "e\u0301", "a"].each do |sample|
  prefix = "p '#{sample}'\n"
  buffer = Parser::Source::Buffer.new("example.rb")
  buffer.source = prefix + "if true\n  foo\nend\n"
  node = Prism::Translation::Parser.new.parse(buffer)
  keyword = node.children.last.loc.keyword
  raise "invalid source range" unless keyword.source == "if" && keyword.begin_pos == prefix.length
end
puts "Source locations OK"
