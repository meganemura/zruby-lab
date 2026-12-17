require "steep"
require "stringio"

original = Steep.log_output
capture = StringIO.new
Steep.logger.level = Logger::INFO
Steep.ui_logger.level = Logger::WARN
Steep.log_output = capture
raise unless Steep.log_output.equal?(capture)
Steep.logger.info("main-stream")
Steep.ui_logger.warn("ui-stream")
raise unless capture.string.include?("main-stream") && capture.string.include?("ui-stream")

path = File.join(File.dirname(ENV.fetch("LAB_TYPED_DIR")), "logger-test.log")
File.write(path, "existing\n")
Steep.log_output = path
raise unless Steep.log_output == path
Steep.logger.info("main-file")
Steep.ui_logger.warn("ui-file")
text = File.read(path)
raise unless text.start_with?("existing\n") && text.include?("main-file") && text.include?("ui-file")
raise if capture.string.include?("main-file")

Steep.log_output = original
raise unless Steep.log_output.equal?(original)
Steep.log_output = 42
abort "integer log output was accepted"
