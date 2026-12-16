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
end
