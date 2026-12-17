# Check the lab's replacement signatures against disposable source copies
# without overwriting any files in the pinned Steep checkout.
require "fileutils"
require_relative "signature_refinements"

upstream, dest = ARGV
%w[Steepfile Gemfile Gemfile.lock steep.gemspec rbs_collection.steep.yaml rbs_collection.steep.lock.yaml sig].each do |name|
  FileUtils.cp_r(File.join(upstream, name), dest)
end
File.symlink(File.join(upstream, ".gem_rbs_collection"), File.join(dest, ".gem_rbs_collection"))
files = []
FileUtils.cp(File.join(__dir__, "sig/rainbow.rbs"), File.join(dest, "sig"))
files << "sig/rainbow.rbs"
SignatureRefinements::FILES.each do |path|
  source = "lib/#{path}.rb"
  sig = "sig/#{path}.rbs"
  FileUtils.mkdir_p(File.dirname(File.join(dest, source)))
  ruby = File.read(File.join(upstream, source))
  File.write(File.join(dest, source), SignatureRefinements.source(path, ruby))
  signature = File.join(dest, sig)
  File.write(signature, SignatureRefinements.read(path, signature))
  files.push(source, sig)
end
%w[equality printer expand keyword location change wire fingerprint source].each do |name|
  source = "#{name}_probe.rb"
  sig = name == "equality" ? "sig/equality.rbs" : "sig/#{name}_probe.rbs"
  probe = File.read(File.join(__dir__, source))
  probe.gsub!(".upcase", ".even?") if %w[expand source].include?(name) && ENV["LAB_CHECK_SIGNATURES"] == "negative"
  if name == "printer" && ENV["LAB_CHECK_SIGNATURES"] == "negative"
    probe.sub!(%q{uri: "file:///example.rb"}, "uri: 42")
    probe.sub!("typing.dump(output)", "typing.dump(42)")
  end
  if name == "location" && ENV["LAB_CHECK_SIGNATURES"] == "negative"
    probe.sub!("assertion.location[:name]", "assertion.location.add_required_child(:other, 0...1)\n    assertion.location[:name]")
  end
  probe.sub!("character: 6", %q{character: "six"}) if name == "change" && ENV["LAB_CHECK_SIGNATURES"] == "negative"
  if name == "wire" && ENV["LAB_CHECK_SIGNATURES"] == "negative"
    probe.sub!("workDoneProgress: true", 'workDoneProgress: "yes"')
    probe.sub!("percentage: 60", 'percentage: "60"')
    probe.sub!('id: "worker"', 'id: :worker')
    probe.sub!('worker.queue << "work"', "worker.queue << 42")
    probe.sub!("reply&.keys", "reply.keys")
    probe.sub!("session.write({ id: 1, result: nil })", "session.write(42)")
    probe.sub!('"::Worker", 0', '"::Worker", :definition')
    probe.sub!("[:id].upcase", "[:id].even?")
  end
  probe.sub!("pair[0].type", "pair[0].even?") if name == "keyword" && ENV["LAB_CHECK_SIGNATURES"] == "negative"
  if name == "fingerprint" && ENV["LAB_CHECK_SIGNATURES"] == "negative"
    probe.sub!("raise unless key.first", "key.size.upcase\n    raise unless key.first")
  end
  File.write(File.join(dest, "lib", source), probe)
  FileUtils.cp(File.join(__dir__, sig), File.join(dest, "sig"))
  files.push("lib/#{source}", sig)
end
File.open(File.join(dest, "check-files"), "w") { |f| f.puts(files) }
