require "open3"
require "tmpdir"
require "rbconfig"
require "fileutils"

lab = File.expand_path("../..", __dir__)
work = File.join(lab, ".work")
upstream = File.join(work, "steep")
fixture = File.join(lab, "steep/test/fixture")
out = Dir.mktmpdir("bench.", work)
puts "Outputs: #{out}"
STDOUT.sync = true
count = Integer(ENV.fetch("SAMPLES", "5"))
raise "SAMPLES must be positive" unless count.positive?
commands = {
  cruby: [RbConfig.ruby, "-I", "#{upstream}/lib", "#{upstream}/exe/steep"],
  zruby: ["#{lab}/steep/run"]
}
if (typed = ENV.delete("LAB_TYPED_DIR"))
  typed = File.expand_path(typed)
  raise "Expected a generated CLI directory" unless File.file?("#{typed}/steep/cli.rb")
  commands[:typed] = [{"LAB_TYPED_DIR" => typed}, *commands.fetch(:zruby)]
end
bulk = File.join(out, "bulk")
FileUtils.cp_r(fixture, bulk)
99.times do |index|
  name = "Sample#{index}"
  File.write("#{bulk}/lib/sample#{index}.rb", <<~CODE)
    class #{name}
      def total(values)
        values.map { |value| value + 1 }.sum
      end
    end
  CODE
  File.open("#{bulk}/sig/example.rbs", "a") do |io|
    io.puts "class #{name}\n  def total: (Array[Integer]) -> Integer\nend"
  end
end
cases = {
  version: [fixture, ["version"], 0],
  check: [fixture, ["check", "-j1"], 1],
  bulk: [bulk, ["check", "-j1"], 1]
}
selected = ARGV.empty? ? cases.keys + [:edit] : ARGV.map(&:to_sym)
raise "Expected version, check, bulk or edit" unless (selected - cases.keys - [:edit]).empty?
File.open("#{out}/timings.tsv", "w") do |log|
  log.sync = true
  log.puts "case\tround\tengine\tseconds\tstatus"
  cases.each do |name, (dir, args, expected)|
    next unless selected.include?(name)
    baseline = nil
    (0..count).each do |round|
      order = commands.keys
      order.rotate!(round)
      order.each do |engine|
        start = Process.clock_gettime(Process::CLOCK_MONOTONIC)
        stdout, stderr, status = Open3.capture3(*commands.fetch(engine), *args, chdir: dir)
        elapsed = Process.clock_gettime(Process::CLOCK_MONOTONIC) - start
        prefix = "#{out}/#{name}.#{round}.#{engine}"
        File.binwrite("#{prefix}.out", stdout)
        File.binwrite("#{prefix}.err", stderr)
        line = [name, round, engine, elapsed.round(6), status.exitstatus].join("\t")
        log.puts line
        puts line
        if expected == 1 && !stdout.include?("Detected 1 problem from 1 file")
          raise "Unexpected diagnostics: #{prefix}"
        end
        baseline ||= [stdout, stderr]
        raise "Unexpected status or output: #{prefix}" unless status.exitstatus == expected && [stdout, stderr] == baseline
      end
    end
  end
  if selected.include?(:edit)
    script = File.join(__dir__, "service.rb")
    commands.each do |engine, cmd|
      args = if engine == :cruby
               [*cmd[0...-1], script]
             else
               env = {"LAB_SCRIPT" => script}
               env["LAB_TYPED_DIR"] = typed if engine == :typed
               [env, *commands.fetch(:zruby)]
             end
      stdout, stderr, status = Open3.capture3(*args, chdir: fixture)
      File.binwrite("#{out}/edit.#{engine}.err", stderr)
      raise "Service failed on #{engine}: #{stderr}" unless status.success? && stderr.empty?
      lines = stdout.lines
      raise "Unexpected service output" unless lines.size == count + 1
      lines.each_with_index do |line, round|
        name, sample, runtime, seconds, code = line.split
        expected = engine == :cruby ? "ruby" : "zruby"
        unless name == "edit" && sample == round.to_s && runtime == expected && Float(seconds).positive? && code == "0"
          raise "Invalid edit measurement: #{line}"
        end
        log.puts [name, sample, engine, seconds, code].join("\t")
      end
    end
  end
end
exec RbConfig.ruby, File.join(__dir__, "report.rb"), "#{out}/timings.tsv"
