module LocationProbe
  def self.check(location)
    assertion = Steep::AST::Node::TypeAssertion.new(location)
    assertion.location[:name]&.source
  end
end
