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

module Enumerable
  unless method_defined?(:chunk_while)
    def chunk_while(&adjacent)
      raise ArgumentError, "no block given" unless adjacent
      Enumerator.new do |out|
        chunk = []
        each do |*values|
          item = values.size > 1 ? values : values.first
          unless chunk.empty? || adjacent.call(chunk.last, item)
            out << chunk
            chunk = []
          end
          chunk << item
        end
        out << chunk unless chunk.empty?
      end
    end
  end
end
