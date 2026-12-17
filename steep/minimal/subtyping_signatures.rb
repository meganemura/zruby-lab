# Use Relation's declared covariant bound wherever the subject can vary
# between types, methods, blocks, functions and parameter lists.
module SubtypingSignatures
  def self.refine(path, content)
    relation = "Relation[::Steep::Subtyping::Relation::_Subject]"
    # Stats counts comparisons of AST types and tests their equality.
    return content.gsub("Relation[untyped]", "Relation[AST::Types::t]") if path == "steep/subtyping/stats"
    return content unless %w[steep/diagnostic/ruby steep/subtyping/check steep/subtyping/result].include?(path)
    content = content.gsub("Relation[untyped]", relation)
    case path
    when "steep/subtyping/check"
      content.sub("def check_type_arg: (Relation[application_type] relation) -> untyped",
                  "def check_type_arg: (Relation[application_type] relation) -> Result::All")
    when "steep/subtyping/result"
      # Skip always raises. The four named failures receive method symbols.
      # UnsatisfiedConstraints delegates its readers to the rescued exception.
      # Infer the entire relation as R. The intersection also gives Base
      # its required bound without widening the value yielded to the block.
      replacements = {
        "def initialize: (#{relation} relation) { (#{relation}) -> t }" =>
          "def initialize: [R] (R & #{relation} relation) { (R) -> t }",
        "(?untyped path) -> untyped" => "(?Array[t] path) -> bot",
        "name: untyped" => "name: Symbol",
        "relation: untyped" => "relation: #{relation}",
        "attr_reader error: untyped" => "attr_reader error: Constraints::UnsatisfiableConstraint",
        "(untyped error)" => "(Constraints::UnsatisfiableConstraint error)",
        "def var: () -> untyped" => "def var: () -> Symbol",
        "def sub_type: () -> untyped" => "def sub_type: () -> AST::Types::t",
        "def super_type: () -> untyped" => "def super_type: () -> AST::Types::t",
        "def result: () -> untyped" => "def result: () -> Result::t"
      }
      replacements.each do |before, after|
        raise "Missing result declaration: #{before}" unless content.gsub!(before, after)
      end
      content
    else
      content
    end
  end
end
