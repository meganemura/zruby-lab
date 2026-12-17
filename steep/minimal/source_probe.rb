require "steep"

class TokenBuilder < Steep::Source::Builder
  def string_value(token)
    raise unless token.size == 2 && token.first.is_a?(String) && token.last.is_a?(Parser::Source::Range)
    result = super
    raise unless result.equal?(token.first)
    result
  end
end

module SourceProbe
  def self.run
    code = <<~'CODE'
      ["a\nb", :hello, ?x, %w[one two], <<~TEXT]
        café
      TEXT
    CODE
    buffer = Parser::Source::Buffer.new("strings.rb", 1, source: code)
    builder = TokenBuilder.new
    range = Parser::Source::Range.new(buffer, 0, 1)
    raise unless Steep::Source::Builder.new.string_value(["a", range]).upcase == "A"
    node = Prism::Translation::Parser34.new(builder).parse(buffer)
    raise unless node.type == :array
    string, symbol, char, words, heredoc = node.children
    raise unless string.children == ["a\nb"] && symbol.children == [:hello]
    raise unless char.children == ["x"] && heredoc.children == ["café\n"]
    raise unless words.children.map(&:children) == [["one"], ["two"]]
  end
end

SourceProbe.run
