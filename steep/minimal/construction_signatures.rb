module ConstructionSignatures
  METHOD = "Symbol method_name, Parser::AST::Node node, args: Array[Parser::AST::Node], " \
           "self_type: AST::Types::t, definition: RBS::Definition?"
  MODULE = "Parser::AST::Node node, RBS::TypeName? module_name"
  CLASS = "Parser::AST::Node node, RBS::TypeName? new_class_name, RBS::TypeName? super_class_name"
  YIELD = "{ (TypeConstruction) -> T } -> T"
  SIGNATURES = {
    "initialize" => "(checker: Subtyping::Check, source: Source, annotations: AST::Annotation::Collection, typing: Typing, context: TypeInference::Context) -> void",
    "with" => "(?annotations: AST::Annotation::Collection, ?context: TypeInference::Context, ?typing: Typing) -> TypeConstruction",
    "for_new_method" => "(#{METHOD}) -> TypeConstruction",
    "with_method_constr" => "[T] (#{METHOD}) #{YIELD}",
    "for_module" => "(#{MODULE}) -> TypeConstruction",
    "with_module_constr" => "[T] (#{MODULE}) #{YIELD}",
    "for_class" => "(#{CLASS}) -> TypeConstruction",
    "with_class_constr" => "[T] (#{CLASS}) #{YIELD}",
    "add_call" => "(TypeInference::MethodCall::t call) -> Pair",
    "masgn_lhs?" => "(Parser::AST::Node lhs) -> bool",
    "bypass_splat" => "(Parser::AST::Node node) { (Parser::AST::Node) -> Pair } -> Pair",
    "eliminate_vars" => "(Interface::MethodType, Array[Symbol], ?to: AST::Types::t) -> Interface::MethodType\n" \
                        "                      | (AST::Types::t, Array[Symbol], ?to: AST::Types::t) -> AST::Types::t",
    "absolute_name" => "(RBS::TypeName name) -> RBS::TypeName?",
    "test_literal_type" => "(AST::Types::Literal::value literal, AST::Types::t? hint) -> AST::Types::t?",
    "to_instance_type" => "(AST::Types::Name::Singleton, ?args: Array[AST::Types::t]?) -> AST::Types::Name::Instance"
  }.freeze

  # Keep line numbers stable for diagnostic mapping. Stages 18 and 19
  # extract only SPECIAL_LVAR_NAMES and have no methods to adapt.
  def self.adapt(source)
    return source unless source.include?("def implement_module(")

    predicate = "checker.factory.class_name?(absolute_name) || checker.factory.module_name?(absolute_name)"
    copy = source.dup
    raise "Missing name predicates" unless copy.sub!(predicate, "absolute_name && (#{predicate})")
    raise "Missing method receiver" unless copy.sub!("self_type: module_context&.instance_type,", "self_type: module_context.instance_type,")
    copy
  end

  def self.refine(content)
    SIGNATURES.each do |name, signature|
      pattern = /^    def #{Regexp.escape(name)}: .*\buntyped\b.*$/
      raise "Missing TypeConstruction##{name}" unless content.sub!(pattern, "    def #{name}: #{signature}")
    end
    content.sub("module_name: RBS::TypeName,", "module_name: RBS::TypeName?,")
  end
end
