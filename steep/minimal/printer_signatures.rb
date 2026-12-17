module PrinterSignatures
  ROOT = "drivers/diagnostic_printer"
  FILES = [ROOT, *%w[base_formatter code_formatter github_actions_formatter].map { |name| "#{ROOT}/#{name}" }].freeze
  POSITION = "{ line: Integer, character: Integer }"
  RANGE = "{ start: #{POSITION}, end: #{POSITION} }"
  DIAGNOSTIC = "{ range: #{RANGE}, severity: Integer, message: String, ?code: String | Integer, " \
               "?codeDescription: ::LanguageServer::Protocol::Interface::CodeDescription::json?, " \
               "?tags: Array[::LanguageServer::Protocol::Constant::DiagnosticTag::t], " \
               "?relatedInformation: Array[::LanguageServer::Protocol::Interface::DiagnosticRelatedInformation::json] }"
  NOTIFICATION = "{ uri: String, diagnostics: Array[#{DIAGNOSTIC}] }"
  NOTIFICATIONS = "Array[#{NOTIFICATION}]"

  def self.annotate(path, source)
    case path
    when "steep/drivers/check"
      old = /#: Array\[LanguageServer::Protocol::Interface::PublishDiagnosticsParams(?: \| Hash)?\]/
      replacement = NOTIFICATIONS
      source = source.sub("ds = message[:params][:diagnostics]", "payload = message[:params] #: #{NOTIFICATION}\n              ds = payload[:diagnostics]")
                     .sub("diagnostic_notifications << message[:params]", "diagnostic_notifications << payload")
                     .sub("if message[:params][:type]", "notice = message[:params] #: { type: Integer, message: String }\n              if notice[:type]")
                     .sub("error_messages << message[:params][:message]", "error_messages << notice[:message]")
    when "steep/diagnostic/lsp_formatter"
      # Stages 22 through 25 keep only the ERROR constant.
      return source unless source.include?("def format(")
      old = "#: LSP::Interface::Diagnostic::json"
      replacement = DIAGNOSTIC
    else
      return source
    end
    raise "Missing diagnostic annotation in #{path}" unless source.match?(old)
    source.sub(old, "#: #{replacement}")
  end

  def self.refine(content)
    content.gsub("Hash[Symbol, untyped] diagnostic", "#{DIAGNOSTIC} diagnostic")
  end
end
