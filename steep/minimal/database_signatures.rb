require_relative "printer_signatures"

module DatabaseSignatures
  # A de-duplication key uses the symbolic role. The worker sends a packed
  # integer combining the role and kind in the same position.
  KEY = "[String, Entry::role, Integer, Integer, Integer, Integer]"
  WIRE = "[String, Integer, Integer, Integer, Integer, Integer]"
  DIAGNOSTICS = "Array[#{PrinterSignatures::DIAGNOSTIC}]"

  def self.refine(content)
    content.sub("type wire = Array[untyped]", "type wire = #{WIRE}")
           .sub("Set[Array[untyped]] seen", "Set[#{KEY}] seen")
           .gsub("diagnostics: Array[untyped]", "diagnostics: #{DIAGNOSTICS}")
           .sub("Hash[Symbol, Array[untyped]]", "Hash[Symbol, #{DIAGNOSTICS}]")
           .sub("def diagnostics: (Pathname path) -> Array[untyped]", "def diagnostics: (Pathname path) -> #{DIAGNOSTICS}")
  end

  def self.messages(content)
    content.sub("diagnostics: Array[untyped]?", "diagnostics: #{DIAGNOSTICS}?")
           .sub("Array[LSPDiagnostic::json]", DIAGNOSTICS)
           .gsub("(params) -> untyped", "(params) -> { method: String, params: params }")
           .gsub("(String id, params) -> untyped", "(String id, params) -> { method: String, id: String, params: params }")
           .sub("(String id) -> untyped", "(String id) -> { method: String, id: String, params: nil }")
           .gsub("(String id, result) -> untyped", "(String id, result) -> { id: String, result: result }")
  end

  def self.annotate(source)
    source.sub("seen = Set[] #: Set[Array[untyped]]", "seen = Set[] #: Set[#{KEY}]")
          .sub("last_column] #: Array[untyped]", "last_column] #: #{KEY}")
          .sub("merged = [] #: Array[untyped]", "merged = [] #: #{DIAGNOSTICS}")
  end
end
