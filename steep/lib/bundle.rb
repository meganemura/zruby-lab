# Scoped to the local Steep fixture. Keep the ZRuby adapters ahead of
# Bundler's gem directories, including the unmodified upstream checkout.
raise "Expected ZRuby" unless RUBY_ENGINE == "zruby"
original = $LOAD_PATH.dup
# The generated binstub passes this option before Bundler is initialized.
if ARGV[1]&.start_with?("--gemfile=")
  ENV["BUNDLE_GEMFILE"] = ARGV[1].delete_prefix("--gemfile=")
end
require_relative "environment"
ENV["GEM_HOME"] = ENV["GEM_PATH"] = ENV.fetch("LAB_GEM_REPO")
Gem.clear_paths
RbConfig::CONFIG["rubyarchdir"] ||= RbConfig::CONFIG.fetch("archdir")
unless Thread.respond_to?(:each_caller_location)
  def Thread.each_caller_location(start = 1, length = nil, &block)
    caller_locations(start + 1, length).each(&block)
  end
end
require "bundler"
require "bundler/cli"
require "bundler/friendly_errors"
require "bundler/cli/exec"
# Populate the local index before Bundler materializes the locked specs.
Bundler.definition.sources.all_sources.each(&:specs)
Bundler.setup
$LOAD_PATH.replace((original + $LOAD_PATH).uniq)
# ZRuby does not invoke method_added when Thor defines the command.
unless Bundler::CLI.commands.key?("exec")
  Bundler::CLI.desc "exec COMMAND", "Run the command in context of the bundle"
  Bundler::CLI.send(:create_command, "exec")
end
Bundler::CLI.start(ARGV)
