require "steep"

# These helpers use no instance state.
constr = Steep::TypeConstruction.allocate
node = Parser::AST::Node
local = node.new(:lvasgn, [:item])
splat = node.new(:splat, [local])
raise unless constr.masgn_lhs?(node.new(:mlhs, [local, splat]))
raise if constr.masgn_lhs?(node.new(:mlhs, [node.new(:send, [nil, :item])]))

pair = Steep::TypeConstruction::Pair.new(type: Steep::AST::Types::Any.instance, constr: constr)
result = constr.bypass_splat(local) do |arg|
  raise unless arg.equal?(local)
  pair
end
raise unless result.equal?(pair)

# An Integer has no children. Reject it before attempting the lookup.
constr.masgn_lhs?(42)
abort "accepted integer"
