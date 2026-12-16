module FlowChecks
  Inference = Steep::TypeInference

  def self.run(factory, checker)
    resolver = RBS::Resolver::ConstantResolver.new(builder: factory.definition_builder)
    constants = Inference::ConstantEnv.new(factory: factory, context: nil, resolver: resolver)
    base = Inference::TypeEnv.new(constants)
    integer = factory.type(RBS::Parser.parse_type("::Integer"))
    string = factory.type(RBS::Parser.parse_type("::String"))
    raise unless base.constant(:Integer, true).first == integer.to_module
    initial = base.assign_local_variables({x: integer})
    changed = initial.assign_local_variables({x: string})
    raise unless initial[:x] == integer && changed[:x] == string && base[:x].nil?
    merged = base.join(initial, changed)
    optional = base.join(initial, base)
    raise unless merged[:x] == Steep::AST::Types::Union.build(types: [integer, string])
    raise unless optional[:x] == Steep::AST::Builtin.optional(integer)
    puts [initial, changed, merged, optional].map { |env| env[:x].to_s }.inspect
    return unless defined?(Inference::LogicTypeInterpreter)

    source = Steep::Source.parse("def run(x)\n  if x\n    call(x)\n  else\n    call(x)\n  end\nend\n",
                                 path: Pathname("flow.rb"), factory: factory)
    condition, yes, no = source.node.children.last.children
    context = context_for(optional, integer)
    typing = Steep::Typing.new(source: source, root_context: context, cursor: nil)
    typing.add_typing(condition, optional[condition], context)
    interpreter = Inference::LogicTypeInterpreter.new(subtyping: checker, typing: typing,
                                                      config: Steep::Interface::Builder::Config.empty)
    truthy, falsy = interpreter.eval(env: optional, node: condition)
    raise if truthy.unreachable || falsy.unreachable
    raise unless truthy.env[yes.children.last] == integer && falsy.env[no.children.last] == Steep::AST::Builtin.nil_type
    puts [truthy.type.to_s, falsy.type.to_s].inspect
    synthesize(factory, checker, context_for(base, integer)) if defined?(Steep::TypeConstruction::Pair)
  end

  def self.context_for(env, receiver)
    mod = Inference::Context::ModuleContext.new(instance_type: receiver, module_type: receiver.to_module,
                                                implement_name: nil, class_name: receiver.name, nesting: nil)
    Inference::Context.new(method_context: nil, block_context: nil, break_context: nil,
                           module_context: mod, self_type: receiver, instance_type: receiver,
                           class_type: receiver.to_module, type_env: env,
                           call_context: Inference::MethodCall::TopLevelContext.new,
                           variable_context: Inference::Context::TypeVariableContext.new([]))
  end

  def self.synthesize(factory, checker, context)
    context = context.with(type_env: context.type_env.assign_local_variables({flag: Steep::AST::Types::Boolean.instance}))
    [
      ["x = 1; convert(x)", "::String"],
      ['x = "a"; convert(x)', "::String", "::String"],
      ["x = flag ? 1 : nil; convert(x)", "::String", "(::Integer | nil)"],
      ["x = flag ? 1 : nil; if x; convert(x); else; convert(0); end", "::String"],
      ['x = flag ? 1 : "a"; convert(x)', "::String", "(::Integer | ::String)"],
      ["x = 1; x", "::Integer"],
      ['x = 1; x = "a"; x', "::String"],
      ["x = 1; y = x; y", "::Integer"],
      ['x = flag ? 1 : "a"; x', "(::Integer | ::String)"],
      ["if flag; x = 1; end; x", "(::Integer | nil)"],
      ["x = flag ? 1 : nil; if x; x; else; 2; end", "::Integer"]
    ].each do |code, expected, incompatible|
      source = Steep::Source.parse("def run(flag); #{code}; end", path: Pathname("flow.rb"), factory: factory)
      typing = Steep::Typing.new(source: source, root_context: context, cursor: nil)
      body = source.node.children.last
      annotations = source.annotations(block: body, factory: factory, context: nil)
      construction = Steep::TypeConstruction.new(checker: checker, source: source, annotations: annotations,
                                                  typing: typing, context: context)
      pair = construction.synthesize(body)
      if incompatible
        raise code unless typing.errors.size == 1
        error = typing.errors.first
        raise code unless error.diagnostic_code == "Ruby::ArgumentTypeMismatch" && error.actual.to_s == incompatible
        raise code unless error.expected.to_s == "::Integer" && error.location.source == "x"
        puts [error.diagnostic_code, error.full_message, error.location.column].inspect
      else
        raise typing.errors.inspect unless typing.errors.empty?
      end
      raise "#{code}: #{pair.type}" unless pair.type.to_s == expected
      puts [code, pair.type.to_s].inspect
    end
  end
end
