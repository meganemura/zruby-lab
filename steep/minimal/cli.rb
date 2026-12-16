require "open3"

dir = File.expand_path(ARGV.fetch(0))
lab = File.expand_path("../..", __dir__)
runner = "#{lab}/steep/run"
typed = {"LAB_TYPED_DIR" => "#{dir}/cli"}
probe = typed.merge("LAB_SCRIPT" => "#{__dir__}/cli_contract.rb")
out, err, status = Open3.capture3(probe, runner)
unless status.exitstatus == 1 && err.include?("Steep::CLI#initialize") && err.include?("expected Array, got Integer (TypeError)")
  abort "CLI contract probe failed #{status.inspect} #{err}"
end
puts out

commands = {
  cruby: ["ruby", "-I#{lab}/.work/steep/lib", "#{lab}/.work/steep/exe/steep"],
  zruby: [runner],
  typed: [runner]
}
subset = File.read("#{dir}/typed.out")
[["code", "lib/formatter.rb", 1], ["github", "lib/formatter.rb", 1], ["code", "lib/sub/good.rb", 0]].each do |style, file, expected|
  outputs = commands.map do |engine, cmd|
    env = engine == :typed ? typed : {"LAB_TYPED_DIR" => nil}
    out, err, status = Open3.capture3(env, "timeout", ENV.fetch("TIMEOUT", "300"), *cmd,
                                     "check", "-j1", "--format=#{style}", file, chdir: "#{dir}/project")
    label = "#{engine}-#{style}-#{File.basename(file)}"
    File.write("#{dir}/#{label}.stdout", out)
    File.write("#{dir}/#{label}.stderr", err)
    File.write("#{dir}/#{label}.status", "#{status.exitstatus}\n")
    abort "#{label} failed (#{status.inspect}) #{err}" unless status.exitstatus == expected && err.empty?
    if expected.zero?
      # Steep picks a random drink for each successful run.
      raise label unless out.sub!(/^No type error detected\. [🫖🍵🧋🧉]$/, "No type error detected.")
    else
      body = out.split("\n\n", 3).fetch(2).delete_suffix("Detected 1 problem from 1 file\n").rstrip
      raise label unless body.include?("Ruby::MethodBodyTypeMismatch") && subset.include?(body)
    end
    out
  end
  raise "#{file} #{style} output differs" unless outputs.uniq.size == 1
  puts "#{file} #{style} exit #{expected}"
end
