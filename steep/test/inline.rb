require_relative "check_project"

runner = CheckProject.new("inline")
FileUtils.mkdir_p("#{runner.project}/lib")
File.write("#{runner.project}/Steepfile", <<~STEEP)
  target :app do
    check "lib", inline: true
  end
STEEP

path = "lib/sample.rb"
file = File.join(runner.project, path)
source = <<~SOURCE
  class Sample
    #: (Integer) -> String
    def label(n)
      n.to_s
    end
  end

  Sample.new.label(1)
SOURCE

# Steep analyzes the file. Separately run the same method on ZRuby to
# check enforcement without relying on the order of multiple failures.
prefix = ENV.fetch("ZRUBY_PREFIX", File.expand_path("../../.work/zruby/zig-out", __dir__))
body = [path, 3, 6, 11, "Ruby::MethodBodyTypeMismatch"]
argument = [path, 8, 17, 22, "Ruby::ArgumentTypeMismatch"]
bad_result = source.sub("n.to_s", "n")
bad_call = source.sub("label(1)", 'label("bad")')
cases = {
  valid: [source, [], nil],
  result: [bad_result, [body], "expected String, got Integer"],
  argument: [bad_call, [argument], "expected Integer, got String"]
}
execute = lambda do |name, failure|
  stdout, stderr, status = Open3.capture3("#{prefix}/bin/zruby", file)
  if failure
    raise "#{name}: #{status} #{stderr}" unless status.exitstatus == 1 && stderr.include?("#{failure} (TypeError)")
  else
    raise "#{name}: #{status} #{stderr}" unless status.success? && stderr.empty?
  end
  raise stdout unless stdout.empty?
end

cases.each do |name, (text, errors, failure)|
  File.write(file, text)
  runner.compare(name, errors)
  execute.call(name, failure)
end

File.write(file, bad_call.sub("n.to_s", "n"))
runner.compare(:mismatch, [body, argument])

File.write(file, source.sub("String", "MissingType"))
runner.compare(:unknown, [[path, 2, 18, 29, "RBS::UnknownTypeName"]])

File.write(file, source.sub("String", "Array["))
runner.compare(:syntax, [[path, 2, 3, 24, "RBS::InlineDiagnostic"]])

# Model the check driver's notification array, which accepts both interface
# objects and hashes, alongside simple element, key and value contracts.
collections = <<~SOURCE
  class Notice
  end
  notifications = [] #: Array[Notice | Hash[Symbol, String]]
  notifications << Notice.new
  notifications << {message: "ok"}
  messages = [] #: Array[String]
  counts = {} #: Hash[Symbol, Integer]
  messages << "ok"
  counts[:ok] = 1
SOURCE
File.write(file, collections)
runner.compare(:collections, [])
execute.call(:collections, nil)

stores = [
  ['messages << 42', 12, 14, "expected String, got Integer"],
  ['counts["bad"] = 1', 7, 12, "expected Symbol, got String"],
  ['counts[:bad] = "two"', 15, 20, "expected Integer, got String"],
  ['notifications << 1', 17, 18, "expected Notice | Hash, got Integer"]
]
# Steep can report all four errors. ZRuby stops at the first failing store.
ranges = stores.each_with_index.map do |(statement, first, last, failure), index|
  File.write(file, collections + statement + "\n")
  execute.call(statement, failure)
  [path, collections.lines.size + index + 1, first, last, "Ruby::ArgumentTypeMismatch"]
end
File.write(file, collections + stores.map(&:first).join("\n") + "\n")
runner.compare(:invalid_stores, ranges)

# Compare static checking without pinning the current depth of ZRuby's
# runtime checks for nested type arguments.
File.write(file, <<~SOURCE)
  items = [] #: Array[Hash[Symbol, String]]
  items << {message: 42}
SOURCE
runner.compare(:nested, [[path, 2, 9, 22, "Ruby::ArgumentTypeMismatch"]])

# Mutate the same hash through the array. Only the local binding differs.
row = <<~SOURCE
  items = [] #: Array[Hash[Symbol, String]]
  row = {message: "ok"}
  items << row
  items.fetch(0)[:message] = 42
SOURCE
mutation = [[path, 4, 27, 29, "Ruby::ArgumentTypeMismatch"]]
File.write(file, row)
runner.compare(:outer_only, mutation)

File.write(file, row.sub('row = {message: "ok"}', '\0 #: Hash[Symbol, String]'))
runner.compare(:bound_row, mutation)
execute.call(:bound_row, "expected String, got Integer")

# Reduce the check driver's record to isolate store checks without loading
# the protocol shims. Steep must point to both bad values.
records = <<~SOURCE
  items = [] #: Array[{ uri: String, diagnostics: Array[Integer] }]
  items << {uri: "file:///example.rb", diagnostics: [1]}
SOURCE
bad_uri = 'items << {uri: 42, diagnostics: [1]}' + "\n"
bad_element = "items << 42\n"
File.write(file, records + bad_uri + bad_element)
runner.compare(:records, [
  [path, 3, 9, 36, "Ruby::ArgumentTypeMismatch"],
  [path, 4, 9, 11, "Ruby::ArgumentTypeMismatch"]
])
File.write(file, records + bad_element)
execute.call(:record_element, "expected Hash, got Integer")
File.write(file, records + bad_uri)
out, err, status = Open3.capture3("#{prefix}/bin/zruby", file)
if status.success? && out.empty? && err.empty?
  puts "Record store accepted an integer URI"
elsif status.exitstatus == 1 && out.empty? && err.include?("expected String, got Integer (TypeError)")
  puts "Record store rejected an integer URI"
else
  raise "Unexpected record store result: #{status} #{out} #{err}"
end
