# Check the lab's replacement signatures against the original implementations
# without overwriting any files in the pinned Steep checkout.
require "fileutils"
require_relative "subtyping_signatures"

upstream, dest = ARGV
%w[Steepfile Gemfile Gemfile.lock steep.gemspec rbs_collection.steep.yaml rbs_collection.steep.lock.yaml sig].each do |name|
  FileUtils.cp_r(File.join(upstream, name), dest)
end
File.symlink(File.join(upstream, ".gem_rbs_collection"), File.join(dest, ".gem_rbs_collection"))
files = []
names = %w[index/source_index subtyping/check subtyping/result subtyping/stats diagnostic/ruby]
(names + SubtypingSignatures::EQUALITY).each do |name|
  path = "steep/#{name}"
  source = "lib/#{path}.rb"
  sig = "sig/#{path}.rbs"
  FileUtils.mkdir_p(File.dirname(File.join(dest, source)))
  FileUtils.cp(File.join(upstream, source), File.join(dest, source))
  signature = File.join(dest, sig)
  if name == "index/source_index"
    FileUtils.cp(File.join(__dir__, "sig/source_index.rbs"), signature)
  else
    File.write(signature, SubtypingSignatures.refine(path, File.read(signature)))
  end
  files.push(source, sig)
end
FileUtils.cp(File.join(__dir__, "sig/equality.rbs"), File.join(dest, "sig"))
FileUtils.cp(File.join(__dir__, "equality_probe.rb"), File.join(dest, "lib"))
files.push("lib/equality_probe.rb", "sig/equality.rbs")
probe = File.read(File.join(__dir__, "expand_probe.rb"))
probe.gsub!(".upcase", ".even?") if ENV["LAB_CHECK_SIGNATURES"] == "negative"
File.write(File.join(dest, "lib/expand_probe.rb"), probe)
FileUtils.cp(File.join(__dir__, "sig/expand_probe.rbs"), File.join(dest, "sig"))
files.push("lib/expand_probe.rb", "sig/expand_probe.rbs")
File.open(File.join(dest, "check-files"), "w") { |f| f.puts(files) }
