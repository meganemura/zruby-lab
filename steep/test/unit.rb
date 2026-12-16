STDOUT.sync = true
class NoMemoryError < Exception; end unless defined?(NoMemoryError)
work = File.expand_path("../../.work", __dir__)
$LOAD_PATH.unshift(*Dir.glob(File.join(work, "gems/{minitest*,rake-*}/lib")))
$LOAD_PATH.unshift(File.join(work, "testlib")) if RUBY_ENGINE == "zruby"
require "minitest/mock"
root = File.join(work, "runtime/test")
cases = ARGV.empty? ? Dir.glob("#{root}/**/*_test.rb").sort : ARGV.map { |name| File.join(root, "#{name}_test.rb") }
ARGV.replace(["--seed", "42"])
ARGV.push("-n", ENV.fetch("TEST_NAME")) if ENV["TEST_NAME"]
cases.each { |file| require file }
exit(Minitest.run(ARGV) ? 0 : 1)
