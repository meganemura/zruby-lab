# Compare identical method bodies in a single process. Only the second
# method in each pair has an inline RBS signature. No relaxed mode.
abort "Unset ZRUBY_RELAXED" if ENV["ZRUBY_RELAXED"]
N = 500_000

def identity(x)
  x
end

#: (Integer) -> Integer
def typed_identity(x)
  x
end

def add(a, b)
  a + b
end

#: (Integer, Integer) -> Integer
def typed_add(a, b)
  a + b
end

def accumulate(x, n)
  sum = 0
  while n > 0
    sum += x
    n -= 1
  end
  sum
end

#: (Integer, Integer) -> Integer
def typed_accumulate(x, n)
  sum = 0
  while n > 0
    sum += x
    n -= 1
  end
  sum
end

def compare(name, plain, typed)
  times = [[], []]
  10.times do |round|
    order = round.odd? ? [1, 0] : [0, 1]
    order.each do |index|
      task = index == 0 ? plain : typed
      start = Process.clock_gettime(Process::CLOCK_MONOTONIC)
      result = task.call
      elapsed = Process.clock_gettime(Process::CLOCK_MONOTONIC) - start
      raise "wrong result in #{name}" unless result == N * 3
      times[index] << elapsed * 1000 unless round.zero?
    end
  end
  a, b = times.map { |samples| samples.sort[4] }
  puts "%-15s %9.3f %9.3f %6.2fx" % [name, a, b, a / b]
end

puts "#{RUBY_ENGINE} #{RUBY_VERSION}, #{N} iterations, median of 9 in ms"
puts "case                plain     typed  ratio"
compare("identity",
        -> { sum = 0; N.times { sum += identity(3) }; sum },
        -> { sum = 0; N.times { sum += typed_identity(3) }; sum })
compare("add",
        -> { sum = 0; N.times { sum = add(sum, 3) }; sum },
        -> { sum = 0; N.times { sum = typed_add(sum, 3) }; sum })
compare("accumulate", -> { accumulate(3, N) }, -> { typed_accumulate(3, N) })
