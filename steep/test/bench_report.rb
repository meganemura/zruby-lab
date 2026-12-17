require "open3"
require "tempfile"
require "rbconfig"

def report(*inputs)
  files = inputs.map do |input|
    file = Tempfile.new("timings")
    file.write(input)
    file.close
    file
  end
  cmd = File.expand_path("../bench/report.rb", __dir__)
  Open3.capture3(RbConfig.ruby, cmd, *files.map(&:path))
ensure
  files&.each(&:unlink)
end

# The control and typed rows arrive in different orders.
rows = <<~DATA
  case round engine seconds status
  check 0 typed 100 1
  check 1 cruby 1 1
  check 1 zruby 2 1
  check 1 control 2 1
  check 2 control 4 1
  check 2 typed 2 1
  check 1 typed 4 1
  check 2 cruby 1 1
  check 2 zruby 2 1
DATA
out, err, status = report(rows, rows)
raise err unless status.success? && out.match?(/^check +4 +1000.000 +2000.000/)
raise out unless out.include?("annotated/control 1.000x")
raise out unless out.include?("median 1.250x, range 0.500x to 2.000x")

[
  rows.sub("2 typed", "3 typed"),
  rows.sub("2 typed", "1 typed"),
  rows.sub("2 typed 2 1", "2 typed 2 0"),
  rows.sub("2 typed 2", "2 typed 0"),
  rows.lines.reject { |line| line.include?("typed") }.join
].each do |input|
  raise "Invalid sample accepted" if report(input).last.success?
end
raise "Cross-file pairing" if report("edit 1 cruby 1 0", "edit 1 zruby 2 0").last.success?
puts "Benchmark report checks passed"
