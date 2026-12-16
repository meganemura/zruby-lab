require_relative "../lib/file"

path = File.join(ARGV.fetch(0), "lock")
File.open(path, "w") do |first|
  raise "chmod" unless first.chmod(0600) == 0
  raise "mode" unless (File.stat(path).mode & 0777) == 0600
  raise "exclusive" unless first.flock(File::LOCK_EX) == 0
  File.open(path, "r") do |second|
    raise "contention" unless second.flock(File::LOCK_SH | File::LOCK_NB) == false
    raise "unlock" unless first.flock(File::LOCK_UN) == 0
    raise "shared" unless second.flock(File::LOCK_SH | File::LOCK_NB) == 0
  end
  first.write("new")
end
File.write(path + ".dst", "old")
raise "rename" unless File.rename(path, path + ".dst") == 0
raise "replace" unless !File.exist?(path) && File.read(path + ".dst") == "new"
puts "File operations OK"
