require "racc/parser"
raise "Native Racc unavailable" unless Racc::Parser.racc_runtime_type == "c"
native = File.join(ENV.fetch("LAB_GEM_REPO"), "gems/racc-1.8.1/lib/racc/cparse.so")
raise "Unexpected Racc extension" unless $LOADED_FEATURES.include?(native)

# Keep catch/throw and iterator breaks in Ruby. Each C method processes
# one reduction or token against the original Racc parser state.
class Racc::CparseParams
  def lab_reduce
    catch(:racc_jump) { lab_reduce_step }
  end

  def lab_lex(lexer, method)
    lexer.__send__(method) do |token|
      break unless lab_lexer_step(token)
      nil
    end
  end
end
