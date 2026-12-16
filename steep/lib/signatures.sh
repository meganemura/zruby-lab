# Sourced once before comparing engines, or by standalone self-check.
(
  source "$lab/steep/lib/gems.sh"
  unpack_gems signatures
  cd "$work/cache"
  mkdir -p ../specifications
  # RBS uses RubyGems to find sig/ directories. These specs are for lookup
  # only. Keep the Prism signatures pinned by rbs_collection.steep.lock.yaml
  # alongside the newer executable dependency pinned by Gemfile.lock.
  ruby -rrubygems/package -e '
    ARGV.each do |file|
      spec = Gem::Package.new(file).spec
      spec.extensions = []
      File.write("../specifications/#{spec.full_name}.gemspec", spec.to_ruby)
    end
  ' rbs-4.3.0.gem prism-2.3.0.gem prism-1.9.0.gem mutex_m-0.3.0.gem
)
# Prefer the host runtime gems and expose the locked signatures as a fallback.
host_path=$(ruby -rrubygems -e 'puts Gem.path.join(File::PATH_SEPARATOR)')
export GEM_PATH="$host_path:$work"
if [[ ! -d $work/steep/.gem_rbs_collection ]]; then
  prism=$(ruby -rrubygems -e 'puts Gem::Specification.find_by_name("prism", "2.3.0").full_gem_path')
  (cd "$work/steep" && ruby -I"$prism/lib" -S rbs --collection rbs_collection.steep.yaml collection install --frozen)
fi
