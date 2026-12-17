require "set"
files = File.readlines(ARGV.fetch(0), chomp: true)
if files.include?("steep/source")
  if RUBY_ENGINE == "ruby"
    $LOAD_PATH.unshift File.join(Gem::Specification.find_by_name("prism", "2.3.0").full_gem_path, "lib")
    gem "parser", "3.3.14.0"
  end
  require "parser/ruby33"
  require "prism"
end
if files.include?("steep/range_extension")
  require "uri"
  require "rainbow"
  require "language_server/protocol"
  Rainbow.enabled = false
end
files.each do |path|
  # Validator aliases RBS constants at class definition time.
  if path == "steep/signature/validator"
    gem "rbs", "4.3.0" if RUBY_ENGINE == "ruby"
    require "rbs"
  end
  require path
end
t = Steep::AST::Types
if files.include?("steep/ast/types/logic")
  require_relative "equality_probe"
  EqualityProbe.run
  if files.include?("steep/source")
    EqualityProbe.arguments
    EqualityProbe.guarded
    # Intentionally outside the static _ClassReader contract.
    missing = Steep::TypeInference::SendArgs::PositionalArgs::MissingArg.new(params: nil)
    [:==, :eql?].each do |operation|
      begin
        missing.public_send(operation, BasicObject.new)
        raise "expected a missing class reader"
      rescue NoMethodError => error
        raise unless error.message.include?("class")
      end
    end
  end
end
# Negative control in a separate process. A fatal contract error is not
# rescuable, so it must never be part of the parity run.
if ARGV[1] == "reject-path"
  Steep::Project::Target.allocate.possible_source_file?(1)
  abort "expected path contract was not enforced"
end
if ARGV[1] == "reject"
  t::Union.new(types: 1)
  abort "expected Array contract was not enforced"
end
atoms = [t::Any, t::Bot, t::Top, t::Void, t::Nil].map do |klass|
  type = klass.instance
  raise unless type.equal?(klass.instance) && type.eql?(type) && type.hash == type.hash
  [nil, false, 0, "any", Object.new].each { |other| raise if type == other || type.eql?(other) }
  raise unless type.free_variables.empty? && type.each_child.to_a.empty?
  puts [type.to_s, type.level, type.map_type { raise }.to_s].inspect
  type
end
builders = []
builders << t::Union if t.const_defined?(:Union, false)
builders << t::Intersection if t.const_defined?(:Intersection, false)
builders.each do |builder|
  nested = builder.build(types: atoms.last(2))
  inputs = [[], [nested, nested], [nested, atoms.last], atoms.reverse]
  atoms.each { |x| inputs << [x] }
  atoms.product(atoms).each { |x, y| inputs << [x, y] }
  inputs.each do |types|
    value = builder.build(types: types)
    copy = builder.build(types: types)
    raise unless value.eql?(copy) && value.hash == copy.hash
    raise unless value.free_variables.empty?
    children = []
    value.each_child { |child| children << child.to_s }
    raise unless children == value.each_child.to_a.map(&:to_s)
    mapped = value.map_type { |child| child }
    puts [builder.name, types.map(&:to_s), value.to_s, value.level, children, mapped.to_s].inspect
  end
end
if t.const_defined?(:Var, false)
  var = t::Var.new(name: :X)
  raise unless var.free_variables == Set[:X] && var.update == var
  puts [var.to_s, var.update(name: :Y).to_s, t::Var.fresh(:X).to_s].inspect
  values = [true, false, :ruby, 42, "a"].map { |x| t::Literal.new(value: x) }
  values << t::Boolean.instance
  values.each do |value|
    puts [value.to_s, value.level, t::Union.build(types: [value, var]).to_s].inspect
  end
end
if t.const_defined?(:Record, false)
  tuple = t::Tuple.new(types: [var, values.last])
  # These legacy location arguments are ignored, even for opaque objects.
  marker = Object.new
  [tuple, t::Union.new(types: [var, values.last])].each do |original|
    [nil, marker].each do |location|
      copy = original.with_location(location)
      raise unless copy == original && !copy.equal?(original)
    end
  end
  raise unless t::Var.fresh(:Y, location: marker).is_a?(t::Var)
  record = t::Record.new(elements: {x: tuple, y: var}, required_keys: Set[:x])
  raise unless record.required?(:x) && record.optional?(:y)
  [tuple, record].each do |type|
    raise unless type.free_variables == Set[:X]
    raise unless type.map_type { |x| x } == type
    puts [type.to_s, type.level, type.each_child.to_a.map(&:to_s)].inspect
  end
end
if defined?(Steep::Interface::Substitution)
  sub = Steep::Interface::Substitution
  raise unless sub.empty.empty?
  replacement = sub.build([:X], [t::Nil.instance])
  raise unless replacement.apply?(var)
  [var, tuple, record, *atoms, *values].each do |type|
    result = type.subst(replacement)
    raise unless result.free_variables.empty?
    puts [type.to_s, result.to_s].inspect
  end
  begin
    sub.build([:X], [])
    raise "missing arity error"
  rescue Steep::Interface::Substitution::InvalidSubstitutionError => error
    puts error.message
  end
end

if t.const_defined?(:Name, false)
  name = RBS::TypeName.new(namespace: RBS::Namespace.root, name: :Array)
  require_relative "equality_probe"
  require "json"
  peer = PredicatePeer.new
  [name.namespace, name].each do |item|
    raise if item == peer || item.eql?(peer)
    raise unless item == item.dup && item.eql?(item.dup)
  end
  relative = RBS::Namespace.new(path: [], absolute: false)
  raise if name.namespace == relative || name == RBS::TypeName.new(namespace: relative, name: :Array)
  unicode = RBS::TypeName.new(namespace: name.namespace, name: :Array名)
  raise unless unicode.to_json == '"::Array名"' && JSON.generate(unicode) == unicode.to_json
  [nil, 1, "ignored", Object.new].each { |state| raise unless unicode.to_json(state) == unicode.to_json }
  options = { ascii_only: true }
  state = JSON::State.new(options)
  raise unless JSON::State.from_state(state).equal?(state)
  raise unless unicode.to_json(options) == '"::Array\u540d"' && unicode.to_json(state) == unicode.to_json(options)

  array = t::Name::Instance.new(name: name, args: [var])
  raise unless replacement.apply?(array) && array.free_variables == Set[:X]
  raise unless array.subst(replacement).free_variables.empty?
  puts [array.to_s, array.to_module.to_s, array.subst(replacement).to_s].inspect
end

if defined?(Steep::AST::Builtin)
  builtin = Steep::AST::Builtin
  [builtin.nil_type, *values].each { |type| puts [type.to_s, type.back_type.to_s].inspect }
  optional = builtin.optional(builtin::Integer.instance_type)
  hash = builtin::Hash.instance_type(optional, fill_untyped: true)
  raise unless builtin::Hash.instance_type?(hash) && !builtin::Array.instance_type?(hash)
  puts [hash.to_s, hash.to_module.to_s].inspect
end

if defined?(Steep::Subtyping::Relation)
  relation = Steep::Subtyping::Relation.new(sub_type: builtin.nil_type, super_type: optional)
  raise unless relation.flip.flip == relation && relation.flip != relation
  raise unless relation.map { |type| type } == relation
  puts [relation.to_s, relation.flip.to_s, relation.to_ary.map(&:to_s)].inspect
end

if defined?(Steep::Subtyping::Result)
  require_relative "expand_probe"
  raise unless ExpandProbe.new.run.success?
  result = Steep::Subtyping::Result
  success = result::Success.new(relation)
  error = result::Failure::UnknownPairError.new(relation: relation.flip)
  failure = result::Failure.new(relation.flip, error)
  all = result::All.new(relation)
  all.add_result(success)
  all.add_result(failure)
  all.add(relation) { raise "evaluated after failure" }
  raise unless all.failure? && all.branches.last.is_a?(result::Skip)
  any = result::Any.new(relation)
  any.add(relation.flip, relation) { |r| r == relation ? success : failure }
  any.add(relation) { raise "evaluated after success" }
  raise unless any.success? && any.branches.last.is_a?(result::Skip)
  raise unless all.failure_path == [failure, all]
  puts [error.message, all.failure_path.map { |r| r.relation.to_s }].inspect
end

if defined?(Steep::Subtyping::Cache)
  cache = Steep::Subtyping::Cache.new
  raise unless cache.no_subtype_cache?
  cache.store_ground(relation, success)
  raise unless cache.ground(relation.flip.flip) == success && !cache.ground(relation.flip)
  open_relation = Steep::Subtyping::Relation.new(sub_type: var, super_type: optional)
  cache[open_relation, nil, nil, nil, {X: builtin.nil_type}] = success
  raise unless cache.subtype(open_relation, nil, nil, nil, {X: builtin.nil_type}) == success
  raise if cache[open_relation, nil, nil, nil, {X: optional}]
  puts [cache.ground_subtypes.size, cache.subtypes.size, cache.no_subtype_cache?].inspect
end

if defined?(Steep::Subtyping::Check)
  module Steep
    def self.logger = self
    def self.tagged(_tag)
      yield
    end
    def self.debug(*_args) = nil
    def self.info(*_args) = nil
    def self.measure(_label) = yield
    def self.measure2(_label) = yield(self)
    def self.sample(_label) = yield
    def self.log_error(error) = raise(error)
  end

  class RootNames < Steep::AST::Types::Factory
    def env = self
    def normalize_module_name(name)
      raise unless name.namespace.absolute?
      name
    end
  end
  builder = Steep::Interface::Builder.new(RootNames.allocate, implicitly_returns_nil: false)
  checker = Steep::Subtyping::Check.new(builder: builder)
  narrow = builtin.nil_type
  pairs = [
    relation,
    relation.map { |type| t::Tuple.new(types: [type, narrow]) },
    relation.map { |type| t::Record.new(elements: {x: type}, required_keys: Set[:x]) }
  ]
  pairs.each do |forward|
    [forward, forward.flip].each do |pair|
      cached = nil
      results = 2.times.map do |round|
        cached = checker.cache.ground(pair) if round == 1
        checker.check(pair, constraints: Steep::Subtyping::Constraints.empty,
                      self_type: nil, instance_type: nil, class_type: nil)
      end
      expected = pair == forward
      raise unless results.all? { |verdict| verdict.success? == expected }
      raise unless cached && cached.equal?(results.last)
      raise unless expected || results.first.failure_path.first.relation.to_s == "::Integer <: nil"
      puts [pair.to_s, expected, results.first.failure_path&.map { |r| r.relation.to_s }].inspect
    end
  end
end

if defined?(Steep::Interface::TypeParam)
  require_relative "inheritance"
end

if defined?(Steep::Drivers::DiagnosticPrinter)
  require_relative "printer_probe"
  PrinterProbe.run($stdout)
end
