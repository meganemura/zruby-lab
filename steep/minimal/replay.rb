# Replay a smoke project in the foreground to expose worker exceptions.
require "steep"

project = Steep::Project.new(steepfile_path: Pathname.pwd + "Steepfile")
Steep::Project::DSL.parse(project, project.steepfile_path.read)
loader = Steep::Services::FileLoader.new(base_dir: project.base_dir)
service = Steep::Services::TypeCheckService.new(project: project)
paths = project.targets.to_h { |target| [target, loader.each_path_in_target(target).to_a.sort] }
changes = paths.values.flatten.uniq.to_h do |path|
  [path, [Steep::Services::ContentChange.string(path.read)]]
end
service.update(changes: changes)
paths.each do |target, files|
  files.each do |path|
    next unless project.target_for_source_path(path) == target
    puts "#{target.name} #{path}"
    file = service.typecheck_source(path: path, target: target)
    file.diagnostics.each { |error| puts "  #{error.diagnostic_code}" }
  end
end
