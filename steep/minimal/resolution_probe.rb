require "steep"
require "stringio"

# Observe the actual arguments and resolver result while Steep checks edits.
module ObserveConstruction
  def absolute_name(name)
    result = super
    puts "name #{name} => #{result || "nil"}"
    result
  end

  def with_method_constr(name, node, args:, self_type:, definition:, &block)
    puts "method #{name} => #{self_type.class}"
    super(name, node, args: args, self_type: self_type, definition: definition, &block)
  end
end
Steep::TypeConstruction.prepend(ObserveConstruction)

project = Steep::Project.new(steepfile_path: Pathname.pwd + "Steepfile")
Steep::Project::DSL.parse(project, File.read("Steepfile"))
target = project.targets.fetch(0)
service = Steep::Services::TypeCheckService.new(project: project)
change = Steep::Services::ContentChange
signature = Pathname("sig/example.rbs")
service.update(changes: { signature => [change.string(signature.read)] })
path = Pathname("lib/example.rb")
[["Example", "42"], ["MissingEntry", "42"], ["Example", '"bad"']].each do |name, body|
  code = <<~SOURCE
    class Example
      # @implements #{name}
      def answer
        #{body}
      end
    end
  SOURCE
  service.update(changes: { path => [change.string(code)] })
  file = service.typecheck_source(path: path, target: target)
  raise "Wrong source summary" unless Steep::Typing.summary(file.node) == "1:0:class Example"
  # The pinned debug helper calls a missing reader after the header.
  output = StringIO.new
  begin
    file.typing.dump(output)
    raise "expected the pinned Typing#dump failure"
  rescue NameError => error
    raise unless error.instance_of?(NameError) && error.name == :nodes
    raise unless output.string == "Typing: \n"
  end
  p file.diagnostics.map(&:class)
end
