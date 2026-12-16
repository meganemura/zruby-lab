# Guard against a different load path silently bypassing the generated sources.
root = ENV.fetch("LAB_TYPED_DIR")
files = Dir.glob("#{root}/**/*.rb")
raise "Missing CLI overlay" unless files.include?("#{root}/steep/cli.rb")
files.delete("#{root}/steep/cli.rb") unless defined?(Steep::CLI)
missing = files - $LOADED_FEATURES
raise "Not loaded: #{missing.join(', ')}" unless missing.empty?
