require "steep"

project = Steep::Project.new(steepfile_path: Pathname.pwd + "Steepfile")
Steep::Project::DSL.parse(project, File.read("Steepfile"))
target = project.targets.fetch(0)
service = Steep::Services::TypeCheckService.new(project: project)
change = Steep::Services::ContentChange
signature = Pathname("sig/example.rbs")
service.update(changes: { signature => [change.string(signature.read)] })
path = Pathname("lib/example.rb")
invalid = path.read
valid = invalid.sub('"42"', "42")
raise "Fixture has changed" if valid == invalid

# One warmup batch, then timed batches of edits using the same signatures.
(0..Integer(ENV.fetch("SAMPLES", "5"))).each do |round|
  start = Process.clock_gettime(Process::CLOCK_MONOTONIC)
  20.times do |i|
    service.update(changes: { path => [change.string(i.even? ? invalid : valid)] })
    file = service.typecheck_source(path: path, target: target)
    errors = file.diagnostics
    if i.even?
      raise "Missing diagnostic" unless errors.size == 1 && errors.first.is_a?(Steep::Diagnostic::Ruby::MethodBodyTypeMismatch)
    else
      raise "Unexpected diagnostic" unless errors.empty?
    end
  end
  elapsed = Process.clock_gettime(Process::CLOCK_MONOTONIC) - start
  puts ["edit", round, RUBY_ENGINE, elapsed / 20, 0].join("\t")
end
