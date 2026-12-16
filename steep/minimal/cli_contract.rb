require "steep"
require "steep/cli"

require_relative "loaded"
puts "Loaded #{Dir.glob(File.join(ENV.fetch("LAB_TYPED_DIR"), "**/*.rb")).size} generated files"

# Record only paths relative to the lab libraries, before running the negative probe.
work = File.expand_path("../../.work", __dir__)
remaining = %w[steep overlay].flat_map do |name|
  prefix = "#{work}/#{name}/lib/"
  $LOADED_FEATURES.grep(%r{\A#{Regexp.escape(prefix)}steep(?:/|\.rb\z)}).map do |path|
    path.delete_prefix(prefix)
  end
end.uniq.sort
File.write(File.join(File.dirname(ENV.fetch("LAB_TYPED_DIR")), "remaining.txt"), remaining.join("\n") + "\n")
puts "Loaded #{remaining.size} Steep files outside the generated tree"

Steep::CLI.new(stdout: STDOUT, stdin: STDIN, stderr: STDERR, argv: 42)
