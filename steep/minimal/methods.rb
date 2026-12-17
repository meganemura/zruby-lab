require_relative "keyword_probe"

gem "parser", "3.3.14.0" if RUBY_ENGINE == "ruby"
require "parser/ruby33"

module MethodChecks
  def self.run(factory, checker)
    node = Parser::Ruby33.parse("def call(x, y:); end")
    type = factory.method_type(RBS::Parser.parse_method_type("(::Parent, y: ::Child) -> void"))
    params = Steep::TypeInference::MethodParams.build(node: node, method_type: type)
    raise unless params.errors.empty?
    types = [:x, :y].map { |name| params[name].var_type.to_s }
    raise unless types == ["::Parent", "::Child"]
    puts types.inspect

    receiver = factory.type(RBS::Parser.parse_type("::Child"))
    diagnostics(factory) if defined?(Steep::Diagnostic::Ruby)
    calls(factory, checker) if defined?(Steep::TypeInference::SendArgs)
    cases = [
      ["(::Parent) -> ::Child", "(::Child) -> ::Parent", nil],
      ["(::Child) -> ::Child", "(::Parent) -> ::Child", :UnknownPairError],
      ["() -> ::Parent", "() -> ::Child", :UnknownPairError],
      ["() -> void", "(::Child) -> void", :ParameterMismatchError],
      ["(?::Parent) -> void", "() -> void", nil],
      ["(*::Parent) -> void", "(::Child, ::Child) -> void", nil],
      ["(?x: ::Parent) -> void", "(x: ::Child) -> void", nil],
      ["(x: ::Parent) -> void", "(?x: ::Child) -> void", :ParameterMismatchError],
      ["(**::Parent) -> void", "(x: ::Child) -> void", nil],
      ["() { () -> void } -> void", "() -> void", :BlockMismatchError],
      ["() ?{ () -> void } -> void", "() -> void", nil],
      ["() { (::Child) -> ::Parent } -> void", "() { (::Parent) -> ::Child } -> void", nil],
      ["() { (::Parent) -> ::Child } -> void", "() { (::Child) -> ::Parent } -> void", :UnknownPairError],
      ["[A] (A) -> A", "(::Child) -> ::Parent", nil],
      ["[A] (A) -> A", "(::Parent) -> ::Child", :UnsatisfiedConstraints]
    ]
    cases.each do |left, right, expected|
      sub, sup = [left, right].map { |text| factory.method_type(RBS::Parser.parse_method_type(text)) }
      pair = Steep::Subtyping::Relation.new(sub_type: sub, super_type: sup)
      result = checker.with_context(self_type: receiver, instance_type: receiver, class_type: receiver.to_module,
                                    constraints: Steep::Subtyping::Constraints.empty) do
        checker.check_generic_method_type(:call, pair)
      end
      path = result.failure_path
      error = path&.first&.error
      kind = error&.class&.name&.split("::")&.last&.to_sym
      raise "#{left} <: #{right} got #{kind}" unless kind == expected && result.success? == expected.nil?
      puts [left, right, kind, path&.map { |step| step.class.name }].inspect
    end
  end

  def self.diagnostics(factory)
    [
      ["def call(); end", "(::Child) -> void", "MethodArityMismatch", "()"],
      ["def call(extra); end", "() -> void", "MethodParameterMismatch", "extra"],
      ["def call(x = nil); end", "(::Child) -> void", "DifferentMethodParameterKind", "x = nil"],
      ["def self.call(x:); end", "() -> void", "MethodParameterMismatch", "x:"],
      ["def 計算(数値:); end", "() -> void", "MethodParameterMismatch", "数値:"]
    ].each do |source, signature, code, span|
      node = Parser::Ruby33.parse(source)
      type = factory.method_type(RBS::Parser.parse_method_type(signature))
      params = Steep::TypeInference::MethodParams.build(node: node, method_type: type)
      raise source unless params.errors.size == 1
      error = params.errors.first
      location = error.location
      raise source unless error.diagnostic_code == "Ruby::#{code}" && error.full_message.include?(signature)
      raise source unless location.source == span && location.line == 1 && location.column == source.index(span)
      puts [source, error.diagnostic_code, error.full_message, location.source, location.line, location.column].inspect
    end
  end

  class CallBuilder < Parser::Builders::Default
    self.emit_kwargs = true
  end

  def self.calls(factory, checker)
    require "stringio"
    missing = "Ruby::InsufficientPositionalArguments"
    missing_keys = "Ruby::InsufficientKeywordArguments"
    extra = "Ruby::UnexpectedKeywordArgument"
    mismatch = "Ruby::ArgumentTypeMismatch"
    [
      ["call(1, x: 2)", "(::Integer, x: ::Object)", []],
      ["call()", "(::Integer)", [[missing, "call()"]]],
      ["call(1, 2)", "(::Integer)", [["Ruby::UnexpectedPositionalArgument", "2"]]],
      ["call(1)", "(::Integer, x: ::Integer, y: ::Object)", [[missing_keys, "call(1)"]]],
      ["call(x: 1, z: 2)", "(x: ::Integer)", [[extra, "z"]]],
      ["call(x: 1)", "()", [[extra, "x"]]],
      ["call(z: 2)", "(x: ::Integer)", [[extra, "z"], [missing_keys, "call(z: 2)"]]],
      ["call(1, 2, x: 3)", "(*::Integer, **::Object)", []],
      ["obj&.call()", "(::Integer, x: ::Object)", [[missing, "call()"], [missing_keys, "call()"]]],
      ["計算(値: 1, 余分: 2)", "(値: ::Integer)", [[extra, "余分"]]],
      ['call("a")', "(::Integer)", [[mismatch, '"a"']]],
      ['call(x: 1)', "(x: ::String)", [[mismatch, "1"]]],
      ['call(1, "a", x: 2)', "(*::Integer, **::String)", [[mismatch, '"a"'], [mismatch, "2"]]],
      ['計算("猫", 値: 2)', "(::String, 値: ::Integer)", []]
    ].each do |source, signature, expected|
      buffer = Parser::Source::Buffer.new("call.rb", 1)
      buffer.source = source
      node = Parser::Ruby33.new(CallBuilder.new).parse(buffer)
      type = factory.method_type(RBS::Parser.parse_method_type("#{signature} -> void"))
      args = Steep::TypeInference::SendArgs.new(node: node, arguments: node.children.drop(2), type: type)
      pairs = []
      forwarded, diagnostics = args.each do |arg|
        case arg
        when Steep::TypeInference::SendArgs::PositionalArgs::NodeParamPair
          pairs << [arg.node, arg.param.type]
        when Steep::TypeInference::SendArgs::KeywordArgs::ArgTypePairs
          KeywordProbe.check(arg)
          pairs.concat(arg.pairs)
        end
      end
      raise if forwarded
      if expected.empty?
        # This fixture has only positional literals and literal keyword pairs.
        count = node.children.drop(2).sum { |n| n.type == :kwargs ? n.children.size * 2 : 1 }
        raise source unless pairs.size == count
      end
      pairs.each do |expr, target|
        raise expr.type.to_s unless [:int, :str, :sym].include?(expr.type)
        literal = Steep::AST::Types::Literal.new(value: expr.children.first)
        actual = target == literal ? literal : literal.back_type
        relation = Steep::Subtyping::Relation.new(sub_type: actual, super_type: target)
        result = checker.check(relation, constraints: Steep::Subtyping::Constraints.empty,
                               self_type: nil, instance_type: nil, class_type: nil)
        if result.failure?
          diagnostics << Steep::Diagnostic::Ruby::ArgumentTypeMismatch.new(
            node: expr, expected: target, actual: actual, result: result
          )
        end
      end
      diagnostics.each do |diagnostic|
        if diagnostic.diagnostic_code == mismatch
          relation = diagnostic.result.relation
          raise source unless diagnostic.full_message.include?(relation.to_s)
        end
      end
      raise source unless diagnostics.map { |d| [d.diagnostic_code, d.location.source] } == expected
      raise source unless diagnostics.all? { |d| d.location.column == source.index(d.location.source) }
      puts [source, pairs.map { |n, t| [n.loc.expression.source, t.to_s] },
            diagnostics.map { |d| [d.diagnostic_code, d.full_message, d.location.source, d.location.column] }].inspect
    end
  end
end
