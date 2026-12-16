require "rubygems/package"
require "fileutils"
repo, cache, manifest = ARGV
specs = File.readlines(manifest).filter_map do |line|
  archive = File.join(cache, line.split.last)
  spec = Gem::Package.new(archive).spec
  if %w[racc rbs].include?(spec.name) || (spec.extensions.empty? && spec.name != "parser")
    FileUtils.cp(archive, File.join(repo, "../zruby/vendor/cache"))
    next
  end
  spec
end
# The pinned ZRuby ships these libraries without RubyGems specifications.
defaults = {
  "strscan" => "3.1.9", "json" => "3.1.0", "securerandom" => "0.4.1",
  "uri" => "1.1.2", "fileutils" => "1.8.1", "bundler" => "4.1.0.beta3",
  "prism" => "2.1.0"
}
defaults.each do |name, version|
  specs << Gem::Specification.new do |s|
    s.name = name
    s.version = version
    s.summary = "ZRuby builtin"
    s.authors = ["ZRuby"]
    s.executables = ["bundle"] if name == "bundler"
  end
end
specs.each do |spec|
  # The lab supplies native extensions separately.
  path = File.join(repo, "gems", spec.full_name)
  if defaults.key?(spec.name)
    # Bundler checks the gem directory even for built-in libraries.
    Dir.mkdir(path)
  else
    File.symlink(File.expand_path("../gems/#{spec.full_name}", cache), path)
  end
  spec.extensions = []
  File.write(File.join(repo, "specifications", "#{spec.full_name}.gemspec"), spec.to_ruby)
end
