require "fileutils"
require "open3"
require "tmpdir"

class CheckProject
  attr_reader :project

  def initialize(prefix)
    lab = File.expand_path("../..", __dir__)
    work = File.join(lab, ".work")
    @out = Dir.mktmpdir("#{prefix}.", work)
    puts "Outputs: #{@out}"
    @project = "#{@out}/project"
    @commands = {
      cruby: ["ruby", "-I#{work}/steep/lib", "#{work}/steep/exe/steep"],
      zruby: ["#{lab}/steep/run"]
    }
  end

  def compare(name, ranges, *args)
    expected = ranges.map do |path, line, first, last, code, level|
      "::#{level || :error} file=#{path},line=#{line},endLine=#{line},col=#{first},endColumn=#{last}::[#{code}]"
    end
    outputs = @commands.map do |engine, cmd|
      base = "#{@out}/#{name}-#{engine}"
      stdout, stderr, status = Open3.capture3("timeout", "90", *cmd, "check", "-j1", "--no-daemon",
                                              "--format=github", *args, chdir: @project)
      File.write("#{base}.stdout", stdout)
      File.write("#{base}.stderr", stderr)
      File.write("#{base}.status", "#{status.exitstatus}\n")
      raise "#{base}: #{status} #{stderr}" unless stderr.empty? && status.exitstatus == (expected.empty? ? 0 : 1)
      actual = stdout.lines.grep(/^::(?:error|warning|notice) /).map { |line| line.split("]", 2).first + "]" }
      raise "#{base}: #{actual.inspect}" unless actual == expected
      if expected.empty?
        raise base unless stdout.sub!(/^No type error detected\. [🫖🍵🧋🧉]$/, "No type error detected.")
      end
      stdout
    end
    raise "#{name}: output differs" unless outputs.uniq.size == 1
    puts "#{name} matched"
  end
end
