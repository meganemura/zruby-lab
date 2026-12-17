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
  end
end
