require "steep"
require "steep/cli"
require_relative "../minimal/loaded" if ENV["LAB_TYPED_DIR"]

raise "Ruby33 loaded eagerly" if $LOADED_FEATURES.any? { |path| path.end_with?("/parser/ruby33.rb") }
call = Prism.parse("1 + 2").value.statements.body.first
raise "Invalid Prism node" unless call.is_a?(Prism::CallNode) && call.name == :+
ast = Parser::Ruby33.parse("1 + 2")
raise "Invalid Ruby33 AST" unless ast.type == :send && ast.children[1] == :+
puts "Prism and lazy Ruby33 OK"
