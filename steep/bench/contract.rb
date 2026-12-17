# Separate process because a failed ZRuby contract terminates the VM.
require "steep/ast/types/helper"
require "steep/ast/types/union"
union = Steep::AST::Types::Union.new(types: 1)
raise "Unexpected Union initialization" unless union.types == 1
