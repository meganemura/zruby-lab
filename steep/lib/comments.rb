# Steep annotations are static hints, not runtime contracts.
require "ripper"
ARGV.each do |root|
  Dir.glob("#{root}/**/*.rb").each do |path|
    source = File.read(path)
    next unless source.include?("#:")
    lines = source.lines
    Ripper.lex(source).each do |(line, column), event, text, _|
      next unless event == :on_comment && text.start_with?("#:")
      lines[line - 1].setbyte(column + 1, 32)
    end
    File.write(path, lines.join)
  end
end
