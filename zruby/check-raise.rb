class TraceProbe < StandardError
  attr_reader :traces

  def set_backtrace(frames)
    (@traces ||= []) << frames
    super(["filtered"])
  end
end

RAISE_LINE = __LINE__ + 2
def capture(*args)
  raise(*args)
rescue TraceProbe => error
  error
end

first = capture(TraceProbe)
raise "missing custom trace" unless first.backtrace == ["filtered"]
raise "setter called more than once" unless first.traces.size == 1
location = first.backtrace_locations.first
raise "incorrect caller" unless location.path == __FILE__ && location.lineno == RAISE_LINE
raise "caller strings" unless first.traces.first.first == location.to_s
raise "new exception on re-raise" unless capture(first).equal?(first)
raise "setter repeated on re-raise" unless first.traces.size == 1

explicit = capture(TraceProbe, "message", ["user:42"])
raise "explicit trace" unless explicit.traces == [["user:42"]] && explicit.backtrace == ["filtered"]
raise "explicit locations" unless explicit.backtrace_locations.nil?

class PrivateTraceProbe < TraceProbe
  private :set_backtrace
end
raise "private setter" unless capture(PrivateTraceProbe).backtrace == ["filtered"]

class SilentTraceProbe < TraceProbe
  def set_backtrace(frames)
    @traces = [frames]
  end
end
silent = capture(SilentTraceProbe)
raise "replaced suppressed trace" unless silent.backtrace.nil?
raise "missing locations" unless silent.backtrace_locations.first.lineno == RAISE_LINE
raise "missing strings" unless silent.traces.first.first == silent.backtrace_locations.first.to_s

require "optparse"
begin
  OptionParser.new.parse!(["--unknown"])
  raise "missing parse error"
rescue OptionParser::InvalidOption => error
  raise "unfiltered parser trace" if error.backtrace.any? { |frame| frame.include?("/optparse.rb:") }
end
puts "Custom backtraces OK"
