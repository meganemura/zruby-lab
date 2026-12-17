module KeywordProbe
  def self.check(args)
    raise unless args[args.size].nil? && args[-args.size - 1].nil?
    args.pairs.each_with_index do |expected, index|
      pair = args[index] or raise
      raise unless pair.equal?(expected)
      raise unless pair[0].type == expected[0].type
      raise unless pair[1].equal?(expected[1])
    end
  end
end
