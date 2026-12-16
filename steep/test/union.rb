require "steep/version"
%w[shared_instance helper any top bot nil union].each do |name|
  require "steep/ast/types/#{name}"
end
t = Steep::AST::Types
n = t::Nil.instance
b = t::Bot.instance
a = t::Any.instance
[[[], b], [[n,n,b], n], [[n,a], a], [[b,t::Top.instance],t::Top.instance]].each do |inputs, expected|
  result = t::Union.build(types: inputs)
  raise "unexpected result" unless result == expected
  puts "#{inputs.map(&:to_s).inspect} => #{result}"
end
puts "Steep #{Steep::VERSION} OK"
