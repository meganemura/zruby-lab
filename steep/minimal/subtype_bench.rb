module SubtypeBench
  def self.check_all(checkers, relations)
    checkers.each do |checker|
      relations.each do |pair, expected|
        result = checker.check(pair, constraints: Steep::Subtyping::Constraints.empty,
                               self_type: nil, instance_type: nil, class_type: nil)
        raise pair.to_s unless result.success? == expected
      end
    end
  end

  def self.run(builder, relations, output)
    samples = {"fresh" => [], "cached" => []}
    8.times do |round|
      order = round.even? ? samples.keys : samples.keys.reverse
      order.each do |mode|
        checkers = Array.new(100) { Steep::Subtyping::Check.new(builder: builder) }
        if mode == "cached"
          check_all(checkers, relations)
          raise unless checkers.all? { |c| relations.all? { |pair, _| c.cache.ground(pair) } }
        else
          raise unless checkers.all? { |c| c.cache.no_subtype_cache? }
        end
        start = Process.clock_gettime(Process::CLOCK_MONOTONIC)
        check_all(checkers, relations)
        elapsed = Process.clock_gettime(Process::CLOCK_MONOTONIC) - start
        samples.fetch(mode) << elapsed * 1000 unless round.zero?
      end
    end
    File.open(output, "w") do |io|
      samples.each do |mode, times|
        io.puts "%s %.3f ms" % [mode, times.sort[3]]
      end
    end
  end
end
