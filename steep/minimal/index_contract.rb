require "steep"

name = RBS::TypeName.parse("::Example")
entry = Steep::Index::SourceIndex::ConstantEntry.new(name: name)
other = Steep::Index::SourceIndex::ConstantEntry.new(name: name)
# Two occurrences of the same constant are structurally equal but distinct.
first = Parser::Ruby33.parse("Example")
second = Parser::Ruby33.parse("Example")
entry.add_reference(first)
other.add_reference(second)
raise unless entry.merge!(other).equal?(entry) && entry.references.size == 2

# An incorrect node must fail before the method reads node.type.
entry.add_definition(42)
