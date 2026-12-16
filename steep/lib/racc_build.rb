require "rubygems/installer"

# Apply the adapter after RubyGems has verified and extracted the archive.
module LabRaccBuild
  def build_extensions
    if spec.full_name == "racc-1.8.1"
      source = File.join(gem_dir, "ext/racc/cparse")
      patch = File.expand_path("../patches/racc.patch", __dir__)
      raise "Racc patch failed" unless system("patch", "-s", "-d", source, "-p1", "-i", patch)
    end
    super
  end
end
Gem::Installer.prepend(LabRaccBuild)
