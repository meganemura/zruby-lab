require "steep"
require "stringio"

# Exercise both arms independently, including mixed stdout and stderr.
capture = StringIO.new
[$stdout, capture].each do |out|
  [$stderr, capture].each do |err|
    init = Steep::Drivers::Init.new(stdout: out, stderr: err)
    raise unless init.stdout.equal?(out) && init.stderr.equal?(err)
  end
end
buffer = RBS::Buffer.new(name: Pathname("output.rb"), content: "")
printer = Steep::Drivers::DiagnosticPrinter.new(stdout: capture, buffer: buffer)
raise unless printer.stdout.equal?(capture)
Steep::Drivers::DiagnosticPrinter.new(stdout: 1, buffer: buffer)
abort "integer output was accepted"
