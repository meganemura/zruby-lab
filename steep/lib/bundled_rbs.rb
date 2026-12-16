lib = File.join(ENV.fetch("LAB_GEM_REPO"), "gems/rbs-4.3.0/lib")
$LOAD_PATH.unshift(lib) unless $LOAD_PATH.first == lib
require "rbs"
%w[rbs.rb rbs_extension.so].each do |file|
  raise "Unexpected RBS load path for #{file}" unless $LOADED_FEATURES.include?(File.join(lib, file))
end
