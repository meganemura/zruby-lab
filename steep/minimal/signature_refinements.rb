# Keep generation and the disposable static check on the same signatures.
require_relative "subtyping_signatures"
require_relative "printer_signatures"

module SignatureRefinements
  OUTPUTS = %w[subtyping/stats drivers/init drivers/diagnostic_printer
               drivers/diagnostic_printer/base_formatter].freeze
  PATH_CHECKS = %w[project/target project/group].freeze
  FILES = (%w[index/source_index subtyping/check subtyping/result subtyping/stats diagnostic/ruby drivers/init] +
           SubtypingSignatures::EQUALITY + PrinterSignatures::FILES + PATH_CHECKS).freeze

  def self.read(path, signature)
    return File.read(File.join(__dir__, "sig/source_index.rbs")) if path == "steep/index/source_index"

    content = File.read(signature)
    name = path.delete_prefix("steep/")
    content = content.gsub(/\bIO\b/, "(IO | ::StringIO)") if OUTPUTS.include?(name)
    if PATH_CHECKS.include?(name)
      # Group delegates to Pattern#=~, which converts strings to Pathname.
      %w[source signature inline_source].each do |kind|
        method = "def possible_#{kind}_file?:"
        changed = content.sub!("#{method} (Pathname path)", "#{method} (Pathname | String path)")
        raise "Missing #{method} in #{path}" unless changed
      end
      content
    elsif PrinterSignatures::FILES.include?(name)
      PrinterSignatures.refine(content)
    else
      SubtypingSignatures.refine(path, content)
    end
  end
end
