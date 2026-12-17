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
  def self.guarded
    reader = ClassPeer.new
    name = RBS::TypeName.new(name: :Demo, namespace: RBS::Namespace.root)
    instance = Steep::AST::Types::Name::Instance.new(name: name, args: [])
    singleton = Steep::AST::Types::Name::Singleton.new(name: name)
    raise if instance == reader || singleton.eql?(reader) || instance == singleton
    raise unless instance.eql?(instance.dup) && singleton == singleton.dup

    node = Parser::AST::Node.new(:arg, [:x])
    param = Steep::TypeInference::MethodParams::PositionalParameter.new(name: :x, type: nil, node: node)
    rest = Steep::TypeInference::MethodParams::PositionalRestParameter.new(name: :x, type: nil, node: node)
    block = Steep::TypeInference::MethodParams::BlockParameter.new(name: :x, type: nil, node: node, optional: false, self_type: nil)
    raise if param == reader || rest.eql?(reader) || block == reader
    raise unless param.eql?(param.dup) && rest == rest.dup && block.eql?(block.dup)
  end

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
