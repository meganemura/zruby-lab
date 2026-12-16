if RUBY_ENGINE == "ruby"
  $LOAD_PATH.unshift File.join(Gem::Specification.find_by_name("prism", "2.3.0").full_gem_path, "lib")
  gem "rbs", "4.3.0"
end
require "rbs"
raise unless RBS::VERSION == "4.3.0"
raise if defined?(Steep::CLI)
%w[namespace type_name].each do |name|
  paths = $LOADED_FEATURES.select { |file| file.end_with?("/rbs/#{name}.rb") }
  raise "Expected one generated RBS source for #{name}" unless paths.size == 1 && paths.first.start_with?(File.dirname(ARGV.fetch(0)) + "/")
end

source = <<~RBS
  class BasicObject
  end
  class Object < BasicObject
  end
  class Module < Object
  end
  class Class < Module
  end
  class Integer < Object
    def convert: (Integer) -> String
  end
  class String < Object
  end
  class Symbol < Object
  end
  module Tagged
  end
  class Parent < Object
  end
  class Child < Parent
    include Tagged
  end
  class Leaf < Child
  end
  class AliasChild = Child
  class Box[out T] < Object
  end
  class Sink[in T] < Object
  end
  class Cell[T] < Object
  end
  class Wrapped[T] < Box[T]
  end
  class Formatter < Object
    def format: (Integer) -> String
  end
  class Other < Object
  end
RBS
env = RBS::Environment.new
parsed = RBS::Source::RBS.new(*RBS::Parser.parse_signature(source))
env.add_source(parsed)
definitions = RBS::DefinitionBuilder.new(env: env.resolve_type_names)
factory = Steep::AST::Types::Factory.new(builder: definitions)
variances = {}
parsed.declarations.grep(RBS::AST::Declarations::Class).each do |decl|
  decl.type_params.each do |param|
    converted = factory.type_param(param)
    restored = factory.type_param_1(converted)
    raise unless restored.name == param.name && restored.variance == param.variance
    variances[decl.name.name] = converted.variance
  end
end
raise unless variances == {Box: :covariant, Sink: :contravariant, Cell: :invariant, Wrapped: :invariant}
puts variances.inspect

builder = Steep::Interface::Builder.new(factory, implicitly_returns_nil: false)
checker = Steep::Subtyping::Check.new(builder: builder)
relations = []
[
  ["Child", "Parent", true],
  ["Leaf", "Parent", true],
  ["Parent", "Child", false],
  ["Leaf", "Tagged", true],
  ["Parent", "Tagged", false],
  ["AliasChild", "Child", true],
  ["Box[::Child]", "Box[::Parent]", true],
  ["Box[::Parent]", "Box[::Child]", false],
  ["Sink[::Child]", "Sink[::Parent]", false],
  ["Sink[::Parent]", "Sink[::Child]", true],
  ["Cell[::Child]", "Cell[::Parent]", false],
  ["Cell[::Parent]", "Cell[::Child]", false],
  ["Wrapped[::Leaf]", "Box[::Parent]", true],
  ["Wrapped[::Leaf]", "Box[::Other]", false],
  ["Leaf", "Other", false]
].each do |left, right, expected|
  sub, sup = [left, right].map { |name| factory.type(RBS::Parser.parse_type("::#{name}")) }
  pair = Steep::Subtyping::Relation.new(sub_type: sub, super_type: sup)
  relations << [pair, expected]
  result = checker.check(pair, constraints: Steep::Subtyping::Constraints.empty,
                         self_type: nil, instance_type: nil, class_type: nil)
  raise pair.to_s unless result.success? == expected
  puts [pair.to_s, result.success?, result.failure_path&.map { |r| r.relation.to_s }].inspect
end

if defined?(Steep::Subtyping::VariableVariance)
  signature = RBS::Parser.parse_type("^(X, Z) -> [Y, Z]", variables: [:X, :Y, :Z])
  variance = Steep::Subtyping::VariableVariance.from_type(factory.type(signature))
  raise unless variance.contravariant?(:X) && variance.covariant?(:Y) && variance.invariant?(:Z)
  child = factory.type(RBS::Parser.parse_type("::Child"))
  parent = factory.type(RBS::Parser.parse_type("::Parent"))
  constraints = Steep::Subtyping::Constraints.new(unknowns: Set[:X, :Y])
  [:X, :Y].each { |name| constraints.add(name, sub_type: child, super_type: parent) }
  context = {variance: variance, self_type: child, instance_type: child, class_type: child.to_module}
  solution = constraints.solution(checker, variables: [:X, :Y], **context)
  raise unless solution[:X] == parent && solution[:Y] == child
  puts [solution[:X].to_s, solution[:Y].to_s].inspect
  impossible = Steep::Subtyping::Constraints.new(unknowns: Set[:X])
  impossible.add(:X, sub_type: parent, super_type: child)
  begin
    impossible.solution(checker, variables: [:X], **context)
    raise "accepted inconsistent bounds"
  rescue Steep::Subtyping::Constraints::UnsatisfiableConstraint => error
    raise unless error.var == :X && error.sub_type == parent && error.super_type == child
    puts [error.class.name, error.var, error.result.relation.to_s].inspect
  end
end

if ARGV[1] == "bench"
  require_relative "subtype_bench"
  SubtypeBench.run(builder, relations, ARGV.fetch(2))
end

if defined?(Steep::TypeInference::MethodParams)
  require_relative "methods"
  MethodChecks.run(factory, checker)
end

if defined?(Steep::TypeInference::TypeEnv)
  require_relative "flow"
  FlowChecks.run(factory, checker)
end

if defined?(Steep::Services::FileLoader)
  require_relative "project"
  ProjectChecks.run(Pathname(ARGV.fetch(0)).dirname + "project")
end
