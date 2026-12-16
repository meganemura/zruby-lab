# Prepare an optional overlay for the pinned Prism and Steep sources.
require "digest"
require "fileutils"

lib = File.join(ARGV.fetch(0), "lib/zruby/4.1.0")
source = File.read("#{lib}/prism/node.rb")
abort "Unexpected Prism node definitions" unless Digest::SHA256.hexdigest(source) == "30fd1daf018f4e7851b277ce05a3394b89b022b68b9989822bfbea9de161dad8"

steep = File.read("overlay/lib/steep.rb")
abort "Unexpected Steep requires" unless steep.sub!('require "parser/ruby33"', <<~CODE.chomp)
  require "parser"
  Parser.autoload :Ruby33, "parser/ruby33"
CODE

dir = "startup/lib"
FileUtils.mkdir_p("#{dir}/prism")
FileUtils.cp("#{lib}/prism.rb", dir)
FileUtils.cp_r("#{lib}/prism/polyfill", "#{dir}/prism")
%w[node_ext parse_result ffi].each do |name|
  FileUtils.cp("#{lib}/prism/#{name}.rb", "#{dir}/prism")
end

header, opening, body = source.partition("module Prism\n")
parts = body.delete_suffix("end\n").split(/(?=^  (?:class|module) )/)
# Keep the module preamble with the first definition.
parts[0, 2] = [parts.first(2).join]
loader = parts.each_slice(5).with_index.map do |group, index|
  chunk = header + opening + group.join + "end\n"
  RubyVM::InstructionSequence.compile(chunk)
  File.write("#{dir}/prism/nodes_#{index}.rb", chunk)
  %Q(require_relative "nodes_#{index}"\n)
end
File.write("#{dir}/prism/node.rb", loader.join)
File.write("#{dir}/steep.rb", steep)
