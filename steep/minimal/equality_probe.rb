# These peers implement only the operation used by the corresponding guard.
class PredicatePeer < BasicObject
  def is_a?(klass)
    false
  end
end

class ClassPeer < BasicObject
  def class
    ::ClassPeer
  end
end

module EqualityProbe
  def self.run
    atom = Steep::AST::Types::Any.instance
    logic = Steep::AST::Types::Logic::Base.instance
    predicate = PredicatePeer.new
    reader = ClassPeer.new
    raise if atom == predicate || atom.eql?(predicate)
    raise if logic == reader || logic.eql?(reader)

    params = Steep::Interface::Function::Params.empty
    function = Steep::Interface::Function.new(params: params, return_type: atom, location: nil)
    block = Steep::Interface::Block.new(type: function, self_type: nil, optional: false)
    relation = Steep::Subtyping::Relation.new(sub_type: atom, super_type: atom)
    raise if params == predicate || params.eql?(predicate)
    raise if function == predicate || function.eql?(predicate)
    raise if block == predicate || block.eql?(predicate)
    raise if relation == predicate || relation.eql?(predicate)
    raise unless relation == relation.flip && relation.eql?(relation.flip)
  end
end
