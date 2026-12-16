# Run the upstream binstub tests against the current engine's bundle wrapper.
require "bundler"
work = File.expand_path("../../.work", __dir__)
$LOAD_PATH.unshift(*Dir.glob(File.join(work, "gems/{minitest*,rake-*}/lib")))
require "minitest/mock"
require File.join(work, "runtime/test/cli_test")

module OfflineBundle
  # Bundler.with_unbundled_env clears RUBYLIB even for a relocated host Ruby.
  HOST_LIB = ENV["RUBYLIB"]

  def env_vars
    super.merge("RUBYLIB" => HOST_LIB)
  end

  def sh(*command, **opts)
    command += %w[--local --no-cache] if command == %w[bundle install]
    super(*command, **opts)
  end
end

CLITest.prepend(OfflineBundle)
exit(Minitest.run(["-n", "/^CLITest#test_binstub_/", "--seed", "42", "-v"]) ? 0 : 1)
