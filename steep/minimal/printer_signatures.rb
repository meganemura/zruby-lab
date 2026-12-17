module PrinterSignatures
  ROOT = "drivers/diagnostic_printer"
  FILES = [ROOT, *%w[base_formatter code_formatter github_actions_formatter].map { |name| "#{ROOT}/#{name}" }].freeze
  POSITION = "{ line: Integer, character: Integer }"
  RANGE = "{ start: #{POSITION}, end: #{POSITION} }"
  DIAGNOSTIC = "{ range: #{RANGE}, severity: Integer, message: String, ?code: String | Integer }"

  def self.refine(content)
    content.gsub("Hash[Symbol, untyped] diagnostic", "#{DIAGNOSTIC} diagnostic")
  end
end
