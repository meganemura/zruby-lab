class << ENV
  def replace(map)
    map = map.to_hash
    to_hash.each_key { |key| delete(key) unless map.key?(key) }
    update(map)
  end
  def to_h(&block)
    to_hash.to_h(&block)
  end
  def keys
    to_hash.keys
  end
  def each(&block)
    to_hash.each(&block)
  end
end
require "steep"
require "steep/cli"
def File.extname(path)
  Pathname(path).extname
end
ENV["GEM_PATH"] = File.expand_path("../../.work", __dir__)
Gem.clear_paths
require "rubygems"
require "bundler"
load File.expand_path("../../.work/steep/exe/steep", __dir__)
