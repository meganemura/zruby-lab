require "lab_process"
require_relative "enumerable"
module LabKeywords
  def self.construct(klass, args)
    keys = args.pop
    klass.new(*args, **keys)
  end
end
require "rubygems"
class Regexp
  unless method_defined?(:names)
    def names
      named_captures.sort_by { |_, indices| indices.first }.map(&:first)
    end
  end
end
load ARGV.shift
