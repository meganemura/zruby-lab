def median(values)
  sorted = values.sort
  (sorted[(sorted.size - 1) / 2] + sorted[sorted.size / 2]) / 2.0
end

samples = {}
ARGV.each do |path|
  File.foreach(path) do |line|
    name, round, engine, seconds, status = line.split
    next if name == "case" || round == "0"
    row = (samples[name] ||= { "cruby" => [], "zruby" => [] })
    row[engine] ||= [] if %w[typed control].include?(engine)
    row.fetch(engine) << Float(seconds)
  end
end
puts "Median wall time after warmup"
printf "%-10s %4s %14s %14s %12s\n", "case", "n", "CRuby (ms)", "ZRuby (ms)", "ZRuby/CRuby"
samples.each do |name, row|
  c, z, t, control = row.values_at("cruby", "zruby", "typed", "control")
  raise "Unpaired samples for #{name}" unless c.size == z.size && !c.empty?
  printf "%-10s %4d %14.3f %14.3f %11.2fx\n", name, c.size, median(c)*1000, median(z)*1000, median(z)/median(c)
  if control
    raise "Unpaired control samples for #{name}" unless control.size == c.size && t
    printf "  control ZRuby %.3f ms (%.2fx CRuby)\n", median(control)*1000, median(control)/median(c)
  end
  if t
    raise "Unpaired typed samples for #{name}" unless t.size == c.size
    printf "  annotated ZRuby %.3f ms (%.2fx CRuby, %.2fx ZRuby)\n", median(t)*1000, median(t)/median(c), median(t)/median(z)
    printf "  annotated/control %.3fx\n", median(t)/median(control) if control
  end
end
