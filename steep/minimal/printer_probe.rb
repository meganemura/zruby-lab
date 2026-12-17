module PrinterProbe
  def self.run(output)
    # Splitting an empty message leaves the code formatter with a nil header.
    buffer = RBS::Buffer.new(name: Pathname("empty.rb"), content: "")
    # @type var point: { line: Integer, character: Integer }
    point = { line: 0, character: 0 }
    # @type var styles: Array["code" | "github"]
    styles = ["code", "github"]
    styles.each do |style|
      printer = Steep::Drivers::DiagnosticPrinter.new(stdout: output, buffer: buffer, formatter: style)
      printer.print({ range: { start: point, end: point }, message: "", severity: 1 }, source: false)
      output.puts if style == "github"
      printer.print({ range: { start: point, end: point }, message: "", severity: 1, code: 42 }, source: false)
      output.puts if style == "github"
    end
  end
end
