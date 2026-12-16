# Scoped to the local Steep fixture. Keep the ZRuby adapters ahead of
# Bundler's gem directories, including the unmodified upstream checkout.
raise "Expected ZRuby" unless RUBY_ENGINE == "zruby"
# Prefer the libraries that bundle install extracted into this project's
# isolated repository. Keep the patched parser and native extension paths.
if ARGV.first == "exec"
  from = File.join(ENV.fetch("LAB_ROOT"), ".work", "gems") + "/"
  to = File.join(ENV.fetch("LAB_GEM_REPO"), "gems") + "/"
  $LOAD_PATH.map! do |path|
    next path unless path.start_with?(from)
    candidate = to + path.delete_prefix(from)
    File.directory?(candidate) ? candidate : path
  end
  at_exit do
    require_relative "../minimal/loaded" if ENV["LAB_TYPED_DIR"]
    ast = $LOADED_FEATURES.find { |file| file.end_with?("/ast.rb") && file.include?("/ast-") }
    raise "Expected the locally installed ast gem" unless ast&.start_with?(to)
  end
end
original = $LOAD_PATH.dup
# The generated binstub passes this option before Bundler is initialized.
if ARGV[1]&.start_with?("--gemfile=")
  ENV["BUNDLE_GEMFILE"] = ARGV[1].delete_prefix("--gemfile=")
end
require_relative "environment"
require_relative "file"
ENV["GEM_HOME"] = ENV["GEM_PATH"] = ENV.fetch("LAB_GEM_REPO")
Gem.clear_paths
RbConfig::CONFIG["rubyarchdir"] ||= RbConfig::CONFIG.fetch("archdir")
unless Thread.respond_to?(:each_caller_location)
  def Thread.each_caller_location(start = 1, length = nil, &block)
    caller_locations(start + 1, length).each(&block)
  end
end
require "bundler"
# Kernel#require_relative dispatches to Bundler.require on this runtime.
# Load the requested file without accidentally activating the Gemfile.
def Bundler.require_relative(path)
  Kernel.require(File.expand_path(path, File.dirname(caller_locations(1, 1).first.path)))
end
require "bundler/cli"
require "bundler/friendly_errors"
require "bundler/cli/exec"
if ARGV.first == "install"
  require_relative "native_build"
  unless Bundler::CLI.commands.key?("install")
    Bundler::CLI.desc "install", "Install dependencies"
    Bundler::CLI.method_option :local, type: :boolean
    Bundler::CLI.method_option "no-cache", type: :boolean
    Bundler::CLI.send(:create_command, "install")
  end
  Bundler::CLI.start(ARGV)
  exit
end
# Populate the local index before Bundler materializes the locked specs.
Bundler.definition.sources.all_sources.each(&:specs)
Bundler.setup
$LOAD_PATH.replace((original + $LOAD_PATH).uniq)
require_relative "racc_adapter"
require_relative "bundled_rbs"
# ZRuby does not invoke method_added when Thor defines the command.
unless Bundler::CLI.commands.key?("exec")
  Bundler::CLI.desc "exec COMMAND", "Run the command in context of the bundle"
  Bundler::CLI.send(:create_command, "exec")
end
Bundler::CLI.start(ARGV)
