require "fileutils"

def prepare_project(root)
  FileUtils.mkdir_p(["lib/skip", "sig/skip", "lib/sub", "sig/sub", "tasks"].map { |dir| File.join(root, dir) })
  File.write("#{root}/Steepfile", <<~STEEP)
    target :app do
      check "lib"
      ignore "lib/skip"
      signature "sig"
      ignore_signature "sig/skip"
      group :sub do
        check "lib/sub"
        signature "sig/sub"
      end
    end
    target :tasks do
      library "pathname"
      check "tasks"
    end
  STEEP
  File.write("#{root}/lib/formatter.rb", "class Formatter; def format(value); value; end; end\n")
  File.write("#{root}/sig/formatter.rbs", "class Formatter < Object\n  def format: (Integer) -> String\nend\n")
  File.write("#{root}/lib/sub/good.rb", "class Good; def format(value); value.to_s; end; end\n")
  File.write("#{root}/sig/sub/good.rbs", "class Good\n  def format: (Integer) -> String\nend\n")
  File.write("#{root}/tasks/build.rb", "1\n")
  File.write("#{root}/lib/skip/ignored.rb", "def (")
  File.write("#{root}/sig/skip/ignored.rbs", "class (")
end
