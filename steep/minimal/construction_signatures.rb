module ConstructionSignatures
  METHOD = "Symbol method_name, Parser::AST::Node node, args: Array[Parser::AST::Node], " \
           "self_type: %s, definition: RBS::Definition?"
  MODULE = "Parser::AST::Node node, RBS::TypeName? module_name"
  CLASS = "Parser::AST::Node node, RBS::TypeName? new_class_name, RBS::TypeName? super_class_name"
  YIELD = "{ (TypeConstruction) -> T } -> T"
  SIGNATURES = {
    "initialize" => "(checker: Subtyping::Check, source: Source, annotations: AST::Annotation::Collection, typing: Typing, context: TypeInference::Context) -> void",
    "with" => "(?annotations: AST::Annotation::Collection, ?context: TypeInference::Context, ?typing: Typing) -> TypeConstruction",
    "for_new_method" => "(#{METHOD % "AST::Types::t"}) -> TypeConstruction",
    # The caller uses safe navigation, but Context requires a non-nil self type.
    "with_method_constr" => "[T] (#{METHOD % "untyped"}) #{YIELD}",
    "for_module" => "(#{MODULE}) -> TypeConstruction",
    "with_module_constr" => "[T] (#{MODULE}) #{YIELD}",
    "for_class" => "(#{CLASS}) -> TypeConstruction",
    "with_class_constr" => "[T] (#{CLASS}) #{YIELD}",
    "add_call" => "(TypeInference::MethodCall::t call) -> Pair",
    "masgn_lhs?" => "(Parser::AST::Node lhs) -> bool",
    "bypass_splat" => "(Parser::AST::Node node) { (Parser::AST::Node) -> Pair } -> Pair",
    "eliminate_vars" => "(Interface::MethodType, Array[Symbol], ?to: AST::Types::t) -> Interface::MethodType\n" \
                        "                      | (AST::Types::t, Array[Symbol], ?to: AST::Types::t) -> AST::Types::t",
    # The resolver can return nil, but implement_module passes it to predicates requiring a name.
    "absolute_name" => "(RBS::TypeName name) -> untyped",
    "test_literal_type" => "(AST::Types::Literal::value literal, AST::Types::t? hint) -> AST::Types::t?",
    "to_instance_type" => "(AST::Types::Name::Singleton, ?args: Array[AST::Types::t]?) -> AST::Types::Name::Instance"
  }.freeze

  def self.refine(content)
    SIGNATURES.each do |name, signature|
      pattern = /^    def #{Regexp.escape(name)}: .*\buntyped\b.*$/
      raise "Missing TypeConstruction##{name}" unless content.sub!(pattern, "    def #{name}: #{signature}")
    end
    content.sub("module_name: RBS::TypeName,", "module_name: RBS::TypeName?,")
  end
end
