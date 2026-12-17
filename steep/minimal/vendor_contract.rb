require "steep"
require "stringio"

capture = StringIO.new
[$stdout, capture].each do |output|
  [$stderr, capture].each do |error|
    [$stdin, capture].each do |input|
      command = Steep::Drivers::Vendor.new(stdout: output, stderr: error, stdin: input)
      raise unless command.stdout.equal?(output) && command.stderr.equal?(error) && command.stdin.equal?(input)
      raise unless command.vendor_dir.nil? && command.clean_before == false
      command.vendor_dir = Pathname("vendor/sigs")
      command.clean_before = true
      raise unless command.vendor_dir == Pathname("vendor/sigs") && command.clean_before
    end
  end
end
command = Steep::Drivers::Vendor.new(stdout: capture, stderr: capture, stdin: capture)
raise unless command.run == 0 && capture.string.include?("deprecated")
# The generated writer must reject an integer before it reaches storage.
command.vendor_dir = 42
abort "accepted integer"
