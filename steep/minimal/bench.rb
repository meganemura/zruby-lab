# One process per variant. Exclude loading and setup from the timed region.
require "set"
File.readlines(ARGV.fetch(0), chomp: true).each { |path| require path }
t = Steep::AST::Types
var = t::Var.new(name: :X)
tuple = t::Tuple.new(types: [var, t::Boolean.instance])
record = t::Record.new(elements: {x: tuple, y: var}, required_keys: Set[:x])
replacement = Steep::Interface::Substitution.build([:X], [t::Nil.instance])
expected = record.subst(replacement)
inputs = [t::Bot.instance, t::Nil.instance, t::Void.instance, t::Nil.instance]
union = t::Union.build(types: inputs)
tasks = {
  "union" => -> { t::Union.build(types: inputs) },
  "substitution" => -> { record.subst(replacement) }
}
tasks.each do |name, task|
  reference = name == "union" ? union : expected
  samples = []
  8.times do |round|
    last = nil
    start = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    2_000.times { last = task.call }
    elapsed = Process.clock_gettime(Process::CLOCK_MONOTONIC) - start
    raise "unstable #{name}" unless last == reference
    samples << elapsed * 1000 unless round.zero?
  end
  puts "%s %.3f ms" % [name, samples.sort[3]]
end
