require "steep"
require "steep/cli"

require_relative "loaded"
puts "Loaded #{Dir.glob(File.join(ENV.fetch("LAB_TYPED_DIR"), "**/*.rb")).size} generated files"
Steep::CLI.new(stdout: STDOUT, stdin: STDIN, stderr: STDERR, argv: 42)
