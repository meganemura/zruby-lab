# ZRuby ships Set without the type parameter declared in core/set.rbs.
#: [Elem]
class Set
end
require "lab_process"
require_relative "enumerable"
module LabKeywords
  def self.construct(klass, args)
    keys = args.pop
    klass.new(*args, **keys)
  end
end
# RubyGems forwards keywords through bind_call, which loses them on ZRuby.
original_warn = Kernel.instance_method(:warn)
require "rubygems"
Kernel.send(:define_method, :warn, original_warn)
Kernel.send(:module_function, :warn)
class Regexp
  unless method_defined?(:names)
    def names
      named_captures.sort_by { |_, indices| indices.first }.map(&:first)
    end
  end
end
