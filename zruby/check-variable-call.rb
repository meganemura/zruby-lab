class MissingCallProbe
  def bare
    absent_name
  end

  def explicit
    self.absent_name
  end

  def parentheses
    absent_name()
  end

  def with_argument
    absent_name 42
  end
end

probe = MissingCallProbe.new
[:bare, :explicit, :parentheses, :with_argument].each do |form|
  begin
    probe.public_send(form)
    raise "missing exception for #{form}"
  rescue NameError => error
    expected = form == :bare ? NameError : NoMethodError
    prefix = form == :bare ? "undefined local variable or method" : "undefined method"
    raise unless error.instance_of?(expected) && error.name == :absent_name
    raise unless error.message.lines.first.chomp == "#{prefix} 'absent_name' for an instance of MissingCallProbe"
  end
end

class HandledCallProbe < MissingCallProbe
  def method_missing(name, *args)
    [name, args]
  end
end
raise unless HandledCallProbe.new.bare == [:absent_name, []]
raise unless HandledCallProbe.new.with_argument == [:absent_name, [42]]
