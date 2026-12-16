require "fileutils"
require "json"
require "open3"
require "tmpdir"

lab = File.expand_path("../..", __dir__)
work = File.join(lab, ".work")
out = Dir.mktmpdir("checkfile.", work)
puts "Outputs: #{out}"
commands = {
  cruby: ["ruby", "-I#{work}/steep/lib", "#{work}/steep/exe/steep"],
  zruby: ["#{lab}/steep/run"]
}

client = "lib/client.rb"
fresh = "lib/new.rb"
sig = "sig/portal.rbs"
disk = {client => "1 + 2\n", sig => "class Portal\n  def self.value: () -> Integer\nend\n"}
edits = [
  [client, "1.no_such_method\n"],
  [sig, disk.fetch(sig).sub("Integer", "String")],
  [client, "Portal.value.upcase\n"],
  [fresh, "Portal.value.even?\n"]
]
clean = edits.map { |path, text| [path, path == fresh ? "Portal.value.size\n" : text] }
broken = edits.map { |path, text| [path, path == sig ? text.sub("String", "") : text] }
cases = {
  clean: [clean, {client => [], fresh => [], sig => []}],
  ruby_error: [edits, {client => [], fresh => ["Ruby::NoMethod"], sig => []}],
  signature_error: [broken, {client => ["Ruby::NoMethod"], fresh => [], sig => ["RBS::SyntaxError"]}]
}

commands.each do |engine, cmd|
  project = File.join(out, engine.to_s)
  FileUtils.mkdir_p(["#{project}/lib", "#{project}/sig"])
  FileUtils.cp("#{__dir__}/fixture/Steepfile", project)
  disk.each { |path, text| File.write("#{project}/#{path}", text) }

  cases.each do |name, (changes, expected)|
    input = changes.map { |path, text| JSON.generate(path: path, content: text) }.join("\n") + "\n"
    [1, 2].each do |jobs|
      label = "#{name}-j#{jobs}"
      base = "#{project}/#{label}"
      stdout, stderr, status = Open3.capture3("timeout", "90", *cmd, "checkfile", "-j#{jobs}", "--stdin",
                                              chdir: project, stdin_data: input)
      File.write("#{base}.stdout", stdout)
      File.write("#{base}.stderr", stderr)
      File.write("#{base}.status", "#{status.exitstatus}\n")
      raise "#{engine} #{label}: #{status} #{stderr}" unless status.success? && stderr.empty?

      rows = stdout.lines.map { |line| JSON.parse(line) }
      codes = rows.to_h { |row| [row.fetch("path"), row.fetch("diagnostics").map { |d| d.fetch("code") }] }
      raise "#{engine} #{label}: #{codes}" unless rows.size == expected.size && codes == expected
      disk.each { |path, text| raise "Changed #{path}" unless File.read("#{project}/#{path}") == text }
      raise "Wrote #{fresh}" if File.exist?("#{project}/#{fresh}")

      # Compare complete JSON lines, preserving duplicates and diagnostic order.
      # Workers may finish files in either order.
      reference = File.readlines("#{out}/cruby/#{name}-j1.stdout")
      raise "#{engine} #{label}: output differs" unless stdout.lines.sort == reference.sort
      puts "#{engine} #{label} matched"
    end
  end
end
