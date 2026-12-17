# Both paths must preserve the String subject inside the block.
class ExpandProbe
  include Steep::Subtyping::Result::Helper

  def run
    pair = Steep::Subtyping::Relation.new(sub_type: "a", super_type: "b")
    Expand(pair) do |relation|
      raise unless relation.equal?(pair) && relation.sub_type.upcase == "A"
      Success(relation)
    end
    Steep::Subtyping::Result::Expand.new(pair) do |relation|
      raise unless relation.equal?(pair) && relation.super_type.upcase == "B"
      Success(relation)
    end
  end
end
