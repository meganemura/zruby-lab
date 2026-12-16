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
def File.extname(path)
  Pathname(path).extname
end
