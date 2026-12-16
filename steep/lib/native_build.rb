require "rubygems/installer"

# Patch the pinned sources only after RubyGems verifies and extracts them.
module LabNativeBuild
  def build_extensions
    case spec.full_name
    when "racc-1.8.1"
      apply_lab_patch("racc", File.join(gem_dir, "ext/racc/cparse"))
    when "rbs-4.3.0"
      apply_lab_patch("rbs", gem_dir)
      apply_lab_patch("rbs-build", gem_dir)
    end
    super
  end

  private

  def apply_lab_patch(name, source)
    patch = File.expand_path("../patches/#{name}.patch", __dir__)
    raise "#{name} patch failed" unless system("patch", "-s", "-d", source, "-p1", "-i", patch)
  end
end
Gem::Installer.prepend(LabNativeBuild)
