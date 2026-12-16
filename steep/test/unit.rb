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
require_relative "../minimal/loaded" if RUBY_ENGINE == "zruby" && ENV["LAB_TYPED_DIR"]
if ENV["LAB_CASES"]
  module LabCaseResults
    def record(result)
      File.open(ENV.fetch("LAB_CASES"), "a") do |io|
        io.puts [result.klass, result.name, result.result_code, result.assertions].join("\t")
      end
      super
    end
  end
  Minitest::CompositeReporter.prepend(LabCaseResults)
end
exit(Minitest.run(ARGV) ? 0 : 1)
