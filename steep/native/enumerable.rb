module Enumerable
  unless method_defined?(:drop)
    def drop(count)
      n = Integer.try_convert(count)
      raise TypeError, "no implicit conversion into Integer" unless n
      raise ArgumentError, "attempt to drop negative size" if n < 0
      result = []
      each do |*items|
        if n > 0
          n -= 1
        else
          result << (items.size > 1 ? items : items.first)
        end
      end
      result
    end
  end
end
