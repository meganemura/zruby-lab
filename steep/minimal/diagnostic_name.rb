require "steep"
klass = Steep::Diagnostic::Ruby
first = klass.const_get(:ImplicitBreakValueMismatch)
second = klass.const_get(:ImplicitBreakValueMismatch)
raise unless first.equal?(second) && first < klass::Base
begin
  klass.const_get(:UnknownDiagnosticForProbe)
  raise "Missing NameError"
rescue NameError => ex
  raise "Lost diagnostic name" unless ex.name == :UnknownDiagnosticForProbe
end
