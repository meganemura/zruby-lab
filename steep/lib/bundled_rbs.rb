lib = File.join(ENV.fetch("LAB_GEM_REPO"), "gems/rbs-4.3.0/lib")
# Keep generated RBS classes ahead of the local gem, while still requiring
# its entry point and native extension.
paths = [ENV["LAB_TYPED_DIR"], lib].compact
$LOAD_PATH.replace((paths + $LOAD_PATH).uniq)
require "rbs"
%w[rbs.rb rbs_extension.so].each do |file|
  raise "Unexpected RBS load path for #{file}" unless $LOADED_FEATURES.include?(File.join(lib, file))
end
