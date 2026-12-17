# Keep generation and the disposable static check on the same signatures.
require_relative "subtyping_signatures"
require_relative "printer_signatures"

module SignatureRefinements
  FILES = (%w[index/source_index subtyping/check subtyping/result subtyping/stats diagnostic/ruby] +
           SubtypingSignatures::EQUALITY + PrinterSignatures::FILES).freeze

  def self.read(path, signature)
    return File.read(File.join(__dir__, "sig/source_index.rbs")) if path == "steep/index/source_index"

    content = File.read(signature)
    if PrinterSignatures::FILES.include?(path.delete_prefix("steep/"))
      PrinterSignatures.refine(content)
    else
      SubtypingSignatures.refine(path, content)
    end
  end
end
