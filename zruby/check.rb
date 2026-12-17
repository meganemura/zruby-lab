LabConstant = :top
module LabMixin
  LabConstant = :included
end
class LabHost
  include LabMixin
  def self.value
    LabConstant
  end
end
raise "constant lookup" unless LabHost.value == :included

key = "ZRUBY_LAB_SNAPSHOT_TEST"
previous = ENV[key]
begin
  ENV[key] = "before"
  snapshot = ENV.to_hash
  ENV[key] = "after"
  raise "environment snapshot" unless snapshot[key] == "before"
ensure
  ENV[key] = previous
end

module LabMissing
  def self.const_missing(name)
    caller_locations(1, 1).first
  end
end
site = Object.new.instance_eval("\n\n\nLabMissing::Example", "Steepfile")
raise "caller location: #{site}" unless site.path == "Steepfile" && site.lineno == 4
begin
  line = __LINE__ + 2
  Object.new(
  ).lab_missing_method
  raise "expected missing method"
rescue NoMethodError => error
  actual = error.backtrace_locations.first.lineno
  raise "chained call at #{actual}, expected #{line}" unless actual == line
end
# The missing constant name must survive rescue, even for a string lookup.
module LabNameError
end
[Object, LabNameError].each do |owner|
  [:LabAbsent, "LabAbsent"].each do |key|
    begin
      owner.const_get(key)
      raise "expected missing constant"
    rescue NameError => error
      raise "wrong missing name" unless error.name == :LabAbsent
    end
  end
end
begin
  LabNameError::OtherMissing
  raise "expected missing constant"
rescue NameError => error
  raise "wrong qualified name" unless error.name == :OtherMissing
end
raise "unexpected name" unless NameError.new("plain").name.nil?
puts "OK"
