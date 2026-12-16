require "parser/ruby33"
load ARGV.fetch(0)
raise "Racc did not use C" unless Racc::Parser.racc_runtime_type == "c"
puts Parser::Ruby33.parse("1 + 2").inspect
class LabTokens
  def initialize(tokens)
    @tokens = tokens + [[false, false]]
  end

  def next_token
    @tokens.shift
  end

  def tokens
    @tokens.each { |token| raise "Unexpected lexer return" unless yield(token).nil? }
  end
end
[
  [[:NUM, 2], [:PLUS, nil], [:NUM, 3]],
  [[:NUM, 2], [:STOP, nil]],
  [[:NUM, 2], [:ERROR, nil]],
  [[:PLUS, nil]]
].each do |tokens|
  [:do_parse, :yyparse].each do |mode|
    parser = LabTokens.new(tokens)
    begin
      result = mode == :do_parse ? parser.do_parse : parser.yyparse(parser, :tokens)
      p [mode, result]
    rescue Racc::ParseError, ArgumentError => error
      p [mode, error.class, error.message]
    end
  end
end

30.times do |i|
  node = Parser::Ruby33.parse("def m(x); x + #{i}; end")
  raise "Invalid method" unless node.type == :def
  GC.start if i % 4 == 0
end
