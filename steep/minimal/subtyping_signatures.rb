# Use Relation's declared covariant bound wherever the subject can vary
# between types, methods, blocks, functions and parameter lists.
module SubtypingSignatures
  AST_TYPES = %w[any boolean bot class instance intersection literal logic nil proc record self top tuple union var void].map do |name|
    "ast/types/#{name}"
  end.freeze

  CLASS_GUARDS = %w[ast/types/name type_inference/method_params].freeze
  EQUALITY = (AST_TYPES + CLASS_GUARDS + %w[
    ast/annotation interface/block interface/function interface/method_type
    interface/type_param services/content_change subtyping/relation
    type_inference/block_params type_inference/method_call
  ]).freeze

  def self.refine(path, content)
    if EQUALITY.include?(path.delete_prefix("steep/"))
      original = "def ==: (untyped other)"
      if CLASS_GUARDS.include?(path.delete_prefix("steep/"))
        return content.gsub(original, "def ==: (::Steep::_ClassReader other)")
      end
      if path == "steep/ast/types/logic"
        content = content.sub(original, "def ==: (::Steep::_ClassReader other)")
      end
      return content.gsub(original, "def ==: (::Steep::_TypePredicate other)")
    end
    relation = "Relation[::Steep::Subtyping::Relation::_Subject]"
    # Both signature diagnostics return result.relation directly.
    if path == "steep/diagnostic/signature"
      return content.gsub("def relation: () -> Subtyping::Relation[AST::Types::t]", "def relation: () -> Subtyping::#{relation}")
    end
    # Stats counts comparisons of AST types and tests their equality.
    if path == "steep/subtyping/stats"
      report = File.read(File.join(__dir__, "sig/stats_report.rbs"))
      return content.gsub("Relation[untyped]", "Relation[AST::Types::t]")
                    .sub("def type_kind: (untyped", "def type_kind: (AST::Types::t")
                    .sub("      def as_json:") { report.lines.map { |line| "      #{line}" }.join + "\n      def as_json:" }
                    .sub("-> Hash[Symbol, untyped]", "-> report_data")
    end
    return content unless %w[steep/diagnostic/ruby steep/subtyping/check steep/subtyping/result].include?(path)
    content = content.gsub("Relation[untyped]", relation)
    case path
    when "steep/diagnostic/ruby"
      # A class or module name may be unresolved, even with @implements.
      content.sub!(/^      class ClassModuleMismatch < Base\n.*?^      end$/m) do |declaration|
        declaration.gsub("name: RBS::TypeName", "name: RBS::TypeName?")
      end
      # TypeConstruction passes the two return types, not the full method signature.
      fields = {
        "node" => "Parser::AST::Node",
        "method_type" => "AST::Types::t",
        # The diagnostic re-reads the optional annotation inside a block.
        "annotation_type" => "AST::Types::t?",
        "result" => "Subtyping::Result::Base",
        "module_name" => "RBS::TypeName",
        "method_name" => "Symbol"
      }
      %w[MethodReturnTypeAnnotationMismatch UnexpectedDynamicMethod].each do |name|
        changed = content.sub!(/^      class #{name} < Base\n.*?^      end$/m) do |declaration|
          declaration.gsub(/(\w+): untyped/) { "#{$1}: #{fields.fetch($1)}" }
        end
        raise "Missing diagnostic declaration: #{name}" unless changed
      end
      content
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
