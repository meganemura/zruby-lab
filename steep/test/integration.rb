# Control the CLI from CRuby so test-runner incompatibilities cannot mask
# the behavior of a ZRuby subprocess.
require "bundler"
require "shellwords"
work = File.expand_path("../../.work", __dir__)
$LOAD_PATH.unshift(*Dir.glob(File.join(work, "gems/{minitest*,rake-*}/lib")))
require "minitest/mock"
root = File.join(work, "runtime/test")
%w[cli cli/checkfile daemon langserver lsp].each { |name| require File.join(root, "#{name}_test.rb") }

module LabCLI
  # Bundler.with_unbundled_env can drop host stdlib paths for a relocated Ruby.
  HOST_LIB = ENV["RUBYLIB"]

  def env_vars
    return super unless ENV["REFERENCE"] == "1"
    {"RUBYLIB" => HOST_LIB}.merge(super)
  end

  def steep
    return [RbConfig.ruby, "-rbundler", File.expand_path("../../.work/steep/exe/steep", __dir__)] if ENV["REFERENCE"] == "1"
    [File.expand_path("../run", __dir__)]
  end
end
module LabLSP
  def langserver_command(steepfile = nil)
    command = [File.expand_path("../run", __dir__), "langserver", "--log-level=error"]
    command << "--steepfile=#{steepfile}" if steepfile
    Shellwords.join(command)
  end
end
[CLITest, CLI::CheckfileTest, DaemonTest].each { |suite| suite.prepend(LabCLI) }
[LangserverTest, LSPTest].each { |suite| suite.prepend(LabLSP) }
exit(Minitest.run(ARGV) ? 0 : 1)
