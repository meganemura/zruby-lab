# One process, one thread, time nested Kernel#require calls without double counting.
module RequireTiming
  STACK = [0.0]
  TIMES = Hash.new(0.0)

  private

  def require(feature)
    STACK.push(0.0)
    start = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    super
  ensure
    elapsed = Process.clock_gettime(Process::CLOCK_MONOTONIC) - start
    TIMES[feature] += elapsed - STACK.pop
    STACK[-1] += elapsed
  end
end

Kernel.prepend(RequireTiming)
require "steep"
require "steep/cli"
puts "#{RUBY_ENGINE} #{Steep::VERSION} total #{RequireTiming::STACK.first.round(3)}s"
RequireTiming::TIMES.sort_by { |_, seconds| -seconds }.first(15).each do |feature, seconds|
  puts "%9.2f ms  %s" % [seconds * 1000, feature.to_s.sub(%r{\A.*/lib/}, "")]
end
