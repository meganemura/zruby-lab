require_relative "check_project"
require_relative "../minimal/prepare_project"

runner = CheckProject.new("groups")
project = runner.project
prepare_project(project)
File.write("#{project}/tasks/build.rb", "1.missing_task\n")
File.write("#{project}/sig/sub/child.rbs", "class ChildCheck\n  def value: () -> Absent\nend\n")

app = ["lib/formatter.rb", 1, 21, 27, "Ruby::MethodBodyTypeMismatch"]
sub = ["sig/sub/child.rbs", 2, 19, 25, "RBS::UnknownTypeName"]
tasks = ["tasks/build.rb", 1, 2, 14, "Ruby::NoMethod"]
cases = {
  target: [%w[--group=app], [app]],
  subgroup: [%w[--group=app.sub], [sub]],
  wildcard: [%w[--group=app.*], [app, sub]],
  combined: [%w[--group=app.sub --group=tasks], [tasks, sub]],
  repeated: [%w[--group=tasks --group=tasks], [tasks]],
  signatures: [%w[--group=app.* --no-type-check], [sub]],
  project: [%w[--group=tasks --validate=project], [tasks, sub]],
  skip: [%w[--group=app.sub --validate=skip], []]
}
cases.each do |name, (args, expected)|
  runner.compare(name, expected, *args)
end
