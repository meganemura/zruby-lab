module FingerprintSignatures
  TYPES = <<~RBS
    type directive_key = bool | Array[String | [String, String?]]
    type annotation_key = Array[String] | [Array[String], Array[annotation_key]]
    type signature_key = [Array[directive_key], Array[RBS::AST::Declarations::t], Array[annotation_key]]
    type superclass_key = [String, ["annots/type_application", Array[String]]?]
    type alias_key = ["annots/class-alias" | "annots/module-alias", String?]
    type inline_decl = ["decls/class", String, superclass_key?, Array[Array[top]]]
                     | ["decls/module", String, Array[Array[top]]]
                     | ["decls/constant", String, String, String?]
                     | ["decls/class_module_alias", alias_key, String, String, String?]
    type fingerprint_key = signature_key | Array[inline_decl]
  RBS

  def self.refine(content)
    content.sub("      class Source\n") { |line| line + TYPES.lines.map { |type| "        #{type}" }.join }
           .sub("attr_reader fingerprint: untyped", "attr_reader fingerprint: fingerprint_key?")
           .sub("(kind, String content) -> untyped", "(kind, String content) -> fingerprint_key?")
           .sub("(RBS::AST::Directives::t) -> untyped", "(RBS::AST::Directives::t) -> directive_key")
           .gsub("RBS::AST::Declarations::t) -> untyped", "RBS::AST::Declarations::t) -> annotation_key")
  end
end
