require "fileutils"
require "open3"

# Preserve the generated loader, source layout and byte offsets. Disable
# only standalone annotations. Trailing type comments remain in both arms.
module AnnotationControl
  def self.verify(command, typed, control)
    [typed, control].each do |root|
      env = {"LAB_TYPED_DIR" => root, "LAB_SCRIPT" => File.join(__dir__, "contract.rb")}
      stdout, stderr, status = Open3.capture3(env, *command)
      valid = if root == typed
                status.exitstatus == 1 && stderr.include?("expected Array, got Integer (TypeError)")
              else
                status.success? && stderr.empty?
              end
      raise "Unexpected contract result in #{root}: #{stdout}#{stderr}" unless valid
    end
  end

  def self.build(typed, dest)
    count = 0
    Dir.glob("**/*.rb", base: typed).each do |path|
      source = File.binread(File.join(typed, path))
      control = source.gsub(/^([ \t]*)#:/) do
        count += 1
        "#{$1}#."
      end
      file = File.join(dest, path)
      FileUtils.mkdir_p(File.dirname(file))
      File.binwrite(file, control)
    end
    raise "No standalone annotations in #{typed}" if count.zero?
    puts "Disabled #{count} standalone annotations for the control"
    dest
  end
end
