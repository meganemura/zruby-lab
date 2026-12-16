require "optparse"

# ZRuby bypasses ParseError#set_backtrace when raising. Apply OptionParser's
# own filter to a copy on read, leaving the exception's stored trace intact.
module LabOptionErrors
  def backtrace
    frames = super
    return frames unless frames && !$DEBUG

    filtered = self.class.filter_backtrace(frames.dup)
    # ZRuby implements catch and Method#to_proc in Ruby. These parser
    # implementation frames precede the calling application's first frame.
    filtered.drop_while { |frame| frame.match?(/\A<internal:(object|method)>:\d+:in '(Kernel#catch|block in Method#to_proc)'\z/) }
  end
end

OptionParser::ParseError.prepend(LabOptionErrors)
