module ProgressSignatures
  TYPES = <<~RBS
    type start_value = { kind: "begin", cancellable: false, title: String, percentage: Integer, ?message: String }
    type report_value = { kind: "report", percentage: Integer, ?message: String }
    type end_value = { kind: "end", ?message: String }
    type create_request = { id: String, method: "window/workDoneProgress/create", params: { token: String } }
    type update = { method: "$/progress", params: { token: String, value: start_value | report_value | end_value } }
    type event = create_request | update
  RBS

  def self.refine(content)
    content.sub("    class WorkDoneProgress\n") { |line| line + TYPES.lines.map { |type| "      #{type}" }.join }
           .gsub("(untyped message)", "(event message)")
  end

  def self.annotate(source)
    source.gsub(/^( +)value = \{ kind: "(begin|report|end)"/) do |line|
      kind = $2 == "begin" ? "start" : $2
      "#{$1}# @type var value: #{kind}_value\n#{line}"
    end
  end
end
