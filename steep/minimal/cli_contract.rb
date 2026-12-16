require "steep"
require "steep/cli"

root = ENV.fetch("LAB_TYPED_DIR")
files = Dir.glob("#{root}/**/*.rb")
raise "Missing CLI overlay" unless files.include?("#{root}/steep/cli.rb")
missing = files - $LOADED_FEATURES
raise "Not loaded: #{missing.join(', ')}" unless missing.empty?
puts "Loaded #{files.size} generated files"
Steep::CLI.new(stdout: STDOUT, stdin: STDIN, stderr: STDERR, argv: 42)
