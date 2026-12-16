if RUBY_ENGINE == "zruby"
  require_relative "../lib/bundled_rbs"
else
  require "rbs"
end

raise "Unexpected RBS version" unless RBS::VERSION == "4.3.0"
source = <<~RBS
  # 日本語 🫖
  class Box[A]
    def map: [B] () { (A) -> B } -> Box[B]
    def fetch: (Integer, ?fallback: A) -> A?
  end
RBS
_, _, declarations = RBS::Parser.parse_signature(source)
box = declarations.fetch(0)
puts box.name
box.members.each do |member|
  location = member.location
  puts [member.name, location.start_pos, location.end_pos, location.source].join(" | ")
  puts member.overloads.fetch(0).method_type
end
puts RBS::Parser.parse_type("Array[String | Integer]")
puts RBS::Parser.parse_method_type("(String, ?Integer) -> bool")
begin
  RBS::Parser.parse_type("Array[")
  raise "Expected an invalid type"
rescue RBS::ParsingError => error
  puts error.message
end
