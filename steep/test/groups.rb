require "open3"
require "tmpdir"
require_relative "../minimal/prepare_project"

lab = File.expand_path("../..", __dir__)
work = File.join(lab, ".work")
out = Dir.mktmpdir("groups.", work)
puts "Outputs: #{out}"
project = "#{out}/project"
prepare_project(project)
File.write("#{project}/tasks/build.rb", "1.missing_task\n")
File.write("#{project}/sig/sub/child.rbs", "class ChildCheck\n  def value: () -> Absent\nend\n")

app = ["lib/formatter.rb", "Ruby::MethodBodyTypeMismatch"]
sub = ["sig/sub/child.rbs", "RBS::UnknownTypeName"]
tasks = ["tasks/build.rb", "Ruby::NoMethod"]
cases = {
  target: [%w[--group=app], [app]],
  subgroup: [%w[--group=app.sub], [sub]],
  wildcard: [%w[--group=app.*], [app, sub]],
  combined: [%w[--group=app.sub --group=tasks], [tasks, sub]],
  repeated: [%w[--group=tasks --group=tasks], [tasks]],
  signatures: [%w[--group=app.* --no-type-check], [sub]],
  project: [%w[--group=tasks --validate=project], [tasks, sub]],
  skip: [%w[--group=app.sub --validate=skip], []]
}
commands = {
  cruby: ["ruby", "-I#{work}/steep/lib", "#{work}/steep/exe/steep"],
  zruby: ["#{lab}/steep/run"]
}
cases.each do |name, (args, expected)|
  outputs = commands.map do |engine, cmd|
    base = "#{out}/#{name}-#{engine}"
    stdout, stderr, status = Open3.capture3("timeout", "90", *cmd, "check", "-j1", "--no-daemon",
                                            "--format=github", *args, chdir: project)
    File.write("#{base}.stdout", stdout)
    File.write("#{base}.stderr", stderr)
    File.write("#{base}.status", "#{status.exitstatus}\n")
    raise "#{base}: #{status} #{stderr}" unless stderr.empty? && status.exitstatus == (expected.empty? ? 0 : 1)
    actual = stdout.scan(/^::error file=([^,]+),.*?::\[([^\]]+)\]/)
    raise "#{base}: #{actual.inspect}" unless actual == expected
    if expected.empty?
      raise base unless stdout.sub!(/^No type error detected\. [🫖🍵🧋🧉]$/, "No type error detected.")
    end
    stdout
  end
  raise "#{name}: output differs" unless outputs.uniq.size == 1
  puts "#{name} matched"
end
