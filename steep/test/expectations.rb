require "fileutils"
require "json"
require "open3"
require "tmpdir"
require "yaml"

lab = File.expand_path("../..", __dir__)
work = File.join(lab, ".work")
out = Dir.mktmpdir("expectations.", work)
puts "Outputs: #{out}"
path = "lib/計算 #1%.rb"
source = %Q{"日本語😺"; 1 + "誤り"\n}
input = JSON.generate(path: path, content: %Q{"😺"; 1.存在しない\n}) + "\n"
commands = {
  cruby: ["ruby", "-I#{work}/steep/lib", "#{work}/steep/exe/steep"],
  zruby: ["#{lab}/steep/run"]
}

commands.each do |engine, cmd|
  project = File.join(out, engine.to_s)
  FileUtils.mkdir_p(["#{project}/lib", "#{project}/sig"])
  FileUtils.cp("#{lab}/steep/test/fixture/Steepfile", project)
  file = File.join(project, path)
  File.write(file, source)
  run = lambda do |name, expected, *args, stdin: ""|
    stdout, stderr, status = Open3.capture3("timeout", "90", *cmd, *args, chdir: project, stdin_data: stdin)
    File.write("#{project}/#{name}.stdout", stdout)
    File.write("#{project}/#{name}.stderr", stderr)
    File.write("#{project}/#{name}.status", "#{status.exitstatus}\n")
    raise "#{engine} #{name} returned #{status}" unless status.exitstatus == expected && stderr.empty?
    stdout
  end

  run.call(:save, 0, "check", "-j1", "--save-expectations")
  yaml = File.join(project, "steep_expectations.yml")
  saved = File.read(yaml)
  File.write("#{project}/original.yml", saved)
  entry, = YAML.safe_load(saved)
  raise unless entry.fetch("file") == path
  diagnostic, = entry.fetch("diagnostics")
  raise unless diagnostic.fetch("code") == "Ruby::UnresolvedOverloading"
  range = diagnostic.fetch("range")
  raise unless range.values_at("start", "end").map { |p| p.values_at("line", "character") } == [[1, 8], [1, 16]]
  replay = run.call(:replay, 0, "check", "-j1", "--with-expectations")
  raise unless replay.include?("1 expected diagnostic")

  overlay = JSON.parse(run.call(:stdin, 0, "checkfile", "-j1", "--stdin", stdin: input))
  raise unless overlay.fetch("path") == path
  issue, = overlay.fetch("diagnostics")
  raise unless issue.fetch("code") == "Ruby::NoMethod" && issue.fetch("message").include?("存在しない")
  raise unless issue.dig("range", "start", "character") == 7 && File.read(file) == source

  File.write(file, "1 + 2\n")
  stale = run.call(:stale, 1, "check", "-j1", "--with-expectations")
  raise unless stale.include?("1 missing diagnostic") && File.read(yaml) == saved
  run.call(:refresh, 0, "check", "-j1", "--save-expectations")
  raise unless YAML.safe_load_file(yaml) == []

  # RBS 4 resolves class and module aliases to their original names.
  # The diagnostic still points to the spelling used in the source.
  aliases = "sig/aliases.rbs"
  FileUtils.cp(File.join(__dir__, "aliases.rbs"), File.join(project, aliases))
  validate = ["check", "-j1", "--validate=project", aliases]
  run.call(:aliases, 0, *validate, "--save-expectations")
  entries = YAML.safe_load_file(yaml)
  raise unless entries.size == 1 && entries.first.fetch("file") == aliases
  diagnostics = entries.first.fetch("diagnostics")
  actual = diagnostics.map do |d|
    raise unless d.values_at("severity", "code") == ["WARNING", "RBS::DeprecatedTypeName"]
    start, finish = d.fetch("range").values_at("start", "end")
    raise unless start.fetch("line") == finish.fetch("line")
    [start.fetch("line"), start.fetch("character"), finish.fetch("character"), d.fetch("message")]
  end
  expected = [
    [4, 35, 44, "OldRecord"], [5, 37, 47, "OldFeature"],
    [9, 20, 29, "OldRecord"], [10, 21, 31, "OldFeature"],
    [11, 24, 35, "OldRecord"], [11, 38, 50, "OldFeature"],
    [12, 13, 20, "old_key"]
  ].map { |line, first, last, name| [line, first, last, "Type `::#{name}` is deprecated"] }
  raise "#{engine} alias diagnostics: #{actual.inspect}" unless actual == expected
  replay = run.call(:alias_replay, 0, *validate, "--with-expectations")
  raise unless replay.include?("7 expected diagnostics")

  # Exercise the older alias spellings without modifying upstream tests.
  diagnostics[4]["message"] = "Type `::RecordAlias` is deprecated"
  diagnostics[5]["message"] = "Type `::FeatureAlias` is deprecated"
  File.write(File.join(project, "legacy.yml"), YAML.dump(entries))
  stale = run.call(:alias_stale, 1, *validate, "--with-expectations=legacy.yml")
  raise unless stale.include?("2 missing diagnostics") && stale.include?("2 unexpected diagnostics")
end
exit system("diff", "-ru", "#{out}/cruby", "#{out}/zruby")
