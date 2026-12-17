def median(values)
  sorted = values.sort
  (sorted[(sorted.size - 1) / 2] + sorted[sorted.size / 2]) / 2.0
end

# Pair by input file and round. Equal sample counts alone can conceal a
# missing arm in one round and a duplicate or extra arm in another.
expected_status = { "version" => "0", "edit" => "0", "check" => "1", "bulk" => "1" }
samples = {}
ARGV.each_with_index do |path, run|
  File.foreach(path).with_index(1) do |line, number|
    next if number == 1 && line.split == %w[case round engine seconds status]
    name, round, engine, seconds, status, extra = line.split
    unless expected_status.key?(name) && status == expected_status[name] && !extra &&
           %w[cruby zruby typed control].include?(engine) && round.match?(/\A\d+\z/)
      raise "Invalid measurement at #{path}:#{number}"
    end
    elapsed = Float(seconds)
    raise "Invalid time at #{path}:#{number}" unless elapsed.finite? && elapsed.positive?
    next if round.to_i.zero?
    row = (samples[name] ||= { "cruby" => {}, "zruby" => {} })
    times = (row[engine] ||= {})
    key = [run, Integer(round, 10)]
    raise "Duplicate measurement at #{path}:#{number}" if times.key?(key)
    times[key] = elapsed
  end
end
raise "No measured rounds" if samples.empty?
puts "Median wall time after warmup"
printf "%-10s %4s %14s %14s %12s\n", "case", "n", "CRuby (ms)", "ZRuby (ms)", "ZRuby/CRuby"
samples.each do |name, row|
  rounds = row.fetch("cruby").keys.sort
  unless row.values.all? { |times| times.keys.sort == rounds } && (!row["control"] || row["typed"])
    raise "Unpaired samples for #{name}"
  end
  c, z, t, control = row.values_at("cruby", "zruby", "typed", "control").map do |times|
    times&.values_at(*rounds)
  end
  printf "%-10s %4d %14.3f %14.3f %11.2fx\n", name, c.size, median(c)*1000, median(z)*1000, median(z)/median(c)
  if control
    printf "  control ZRuby %.3f ms (%.2fx CRuby)\n", median(control)*1000, median(control)/median(c)
  end
  if t
    printf "  annotated ZRuby %.3f ms (%.2fx CRuby, %.2fx ZRuby)\n", median(t)*1000, median(t)/median(c), median(t)/median(z)
    if control
      ratios = t.zip(control).map { |active, disabled| active / disabled }
      printf "  annotated/control %.3fx\n", median(t)/median(control)
      printf "  per-round ratios: median %.3fx, range %.3fx to %.3fx\n", median(ratios), *ratios.minmax
    end
  end
end
