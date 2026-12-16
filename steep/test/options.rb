require "open3"
require "tmpdir"

lab = File.expand_path("../..", __dir__)
work = File.join(lab, ".work")
out = Dir.mktmpdir("options.", work)
puts "Outputs: #{out}"
fixture = File.join(lab, "steep/test/fixture")
invalid = File.join(out, "invalid-project")
Dir.mkdir(invalid)
File.write(File.join(invalid, "Steepfile"), <<~RUBY)
  target :app do
    check "lib"
    bad_option :wrong
  end
RUBY
commands = {
  cruby: ["ruby", "-I#{work}/steep/lib", "#{work}/steep/exe/steep"],
  zruby: ["#{lab}/steep/run"]
}

def normalize(stderr, status, work)
  if status == 1
    return stderr.sub(/\A\d{4}-\d\d-\d\d \d\d:\d\d:\d\d\.\d{3}: (?=ERROR: \[Steep )/, "")
  end
  return stderr unless status == 2

  # Keep Steep line numbers, frame order and method names. Interpreter and
  # optparse implementation paths and their line numbers are version specific.
  origins = {}
  stderr.lines.map do |line|
    if (root = ENV["LAB_TYPED_DIR"])
      line = line.sub(%r{^  #{Regexp.escape(root)}/(steep(?:/[a-z0-9_/]+)?\.rb):(\d+):}) do
        path, number = $1, Integer($2)
        map = origins[path] ||= File.readlines("#{root}/../origins/#{path}", chomp: true)
        "  lib/#{path}:#{map.fetch(number - 1)}:"
      end
    end
    line.sub(%r{\A  #{Regexp.escape(work)}/(?:overlay|steep)/}, "  ")
        .sub(%r{\A  lib/steep/cli\.rb:\d+:in (?='Kernel#tap')}, "  runtime:in ")
        .sub(%r{\A  lib/steep/project/dsl\.rb:\d+:in (?='BasicObject#instance_eval')}, "  runtime:in ")
        .sub(%r{\A  (?:<internal:[^>]+>|/.*/optparse\.rb):\d+:in }, "  runtime:in ")
  end.join
end

cases = {
  help: [0, "--help"],
  check_help: [0, "check", "--help"],
  checkfile_help: [0, "checkfile", "--help"],
  project_help: [0, "project", "--help"],
  stats_help: [0, "stats", "--help"],
  conflicting_inputs: [1, "check", "-e", "42", "example.rb"],
  missing_jobs: [2, "check", "--jobs"],
  stats_format: [2, "stats", "--format=notvalid", "-j1"],
  unknown: [1, "unknown"],
  missing_config: [1, "check", "-j1", "--steepfile=absent"],
  invalid_config: [2, "check", "-j1"],
  invalid: [2, "check", "--bad"],
  format: [2, "check", "--format=nope"],
  severity: [2, "check", "--severity-level=oops"],
  jobs: [2, "check", "--jobs=no"],
  missing_argument: [2, "check", "-e"]
}
cases.each do |name, (expected, *args)|
  puts "Testing #{name}"
  project = name == :invalid_config ? invalid : fixture
  commands.each do |engine, command|
    stdout, stderr, status = Open3.capture3("timeout", "90", *command, *args, chdir: project)
    prefix = "#{out}/#{name}.#{engine}"
    File.write("#{prefix}.stdout", stdout)
    File.write("#{prefix}.stderr", stderr)
    File.write("#{prefix}.status", "#{status.exitstatus}\n")
    abort "Unexpected #{status} for #{prefix}" unless status.exitstatus == expected
    File.write("#{prefix}.normalized", normalize(stderr, expected, work))
  end
  %w[stdout normalized].each do |stream|
    paths = commands.keys.map { |engine| "#{out}/#{name}.#{engine}.#{stream}" }
    abort "Mismatch for #{name}" unless system("diff", "-u", *paths)
  end
end
