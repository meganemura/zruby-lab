require "steep"

module FingerprintProbe
  def self.run
    source = Steep::Server::SignatureChangeDetector::Source
    signature = <<~RBS
      use Foo::Bar as X, Foo::*
      class Demo
        class Inner
          %a{pure}
          def size: () -> Integer
        end
      end
    RBS
    rbs = source.new(:rbs, signature)
    key = rbs.fingerprint or raise
    raise unless key.first == [[["Foo::Bar", "X"], "Foo::"]]
    # @type var empty: Array[String]
    empty = []
    raise unless key.last == [[empty, [[empty, [["pure"]]]]]]
    rbs.push("# Documentation\n" + signature)
    raise if rbs.updated?
    rbs.push(signature.sub("Integer", ")"))
    raise if rbs.updated?
    raise unless rbs.fingerprint == key
    rbs.push(signature)
    raise if rbs.updated?
    rbs.push(signature.sub("pure", "deprecated"))
    raise unless rbs.updated?
    raise if rbs.updated?

    ruby = <<~RUBY
      class Demo < Base
        #: () -> Integer
        def size = 1
      end
    RUBY
    inline = source.new(:inline, ruby)
    raise unless inline.fingerprint
    inline.push(ruby.sub("= 1", "= 2"))
    raise if inline.updated?
    documented = ruby.sub("  #:", "  # Documentation\n  #:")
    inline.push(documented)
    raise unless inline.updated?
    inline.push(documented.sub("Integer", "String"))
    raise unless inline.updated?
    raise if inline.updated?
  end
end

FingerprintProbe.run
