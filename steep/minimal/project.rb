module ProjectChecks
  def self.run(root)
    project = Steep::Project.new(steepfile_path: root + "Steepfile")
    Steep::Project::DSL.parse(project, project.steepfile_path.read)
    target, tasks = project.targets
    raise unless target.name == :app && tasks.name == :tasks
    raise unless target.target_options.nil? && tasks.target_options.libraries == ["pathname"]
    # The CLI and upstream Steepfile tests pass both path representations.
    ["lib/sub/good.rb", Pathname("lib/sub/good.rb")].each do |path|
      raise unless target.possible_source_file?(path).name == :sub
      raise if target.possible_inline_source_file?(path)
    end
    ["sig/sub/good.rbs", Pathname("sig/sub/good.rbs")].each do |path|
      raise unless target.possible_signature_file?(path).name == :sub
    end
    loader = Steep::Services::FileLoader.new(base_dir: project.base_dir)
    paths = loader.each_path_in_target(target).to_a.sort
    puts [target.name, paths.map(&:to_s), target.code_diagnostics_config.size].inspect
    raise unless paths.map(&:to_s) == %w[lib/formatter.rb lib/sub/good.rb sig/formatter.rbs sig/sub/good.rbs]
    raise unless loader.each_path_in_target(tasks).map(&:to_s) == ["tasks/build.rb"]
    raise unless project.group_for_source_path(root + "lib/sub/good.rb").name == :sub
    raise unless project.group_for_signature_path(root + "sig/sub/good.rbs").name == :sub
    raise if project.target_for_path(root + "lib/skip/ignored.rb") || project.target_for_path(root + "sig/skip/ignored.rbs")

    raise unless target.code_diagnostics_config.size == 57
    raise unless target.code_diagnostics_config[Steep::Diagnostic::Ruby::MethodBodyTypeMismatch] == :error
    puts Steep::Diagnostic::Ruby::ALL.map(&:name).sort.inspect
    signatures, sources = paths.partition { |path| project.target_for_signature_path(path) }
    env_loader = target.new_env_loader
    signatures.each { |path| env_loader.add(path: root + path) }
    env = RBS::Environment.from_loader(env_loader).resolve_type_names
    definitions = RBS::DefinitionBuilder.new(env: env)
    factory = Steep::AST::Types::Factory.new(builder: definitions)
    builder = Steep::Interface::Builder.new(factory, implicitly_returns_nil: target.implicitly_returns_nil)
    checker = Steep::Subtyping::Check.new(builder: builder)
    resolver = RBS::Resolver::ConstantResolver.new(builder: definitions)
    sources.each do |path|
      file = FlowChecks.check_file((root + path).read, factory, checker, resolver, path: path)
      verify(file, path, path.to_s == "lib/formatter.rb" ? %w[::Integer ::String] : nil)
    end
    incremental(project, target, paths) if defined?(Steep::Services::SignatureService)
  end

  def self.verify(file, path, mismatch)
    raise unless file.path == path && file.typing
    errors = file.diagnostics
    render(path, file.content, errors) if defined?(Steep::Drivers::DiagnosticPrinter)
    raise path.to_s unless errors.map(&:diagnostic_code) == (mismatch ? ["Ruby::MethodBodyTypeMismatch"] : [])
    raise if mismatch && [errors.first.actual.to_s, errors.first.expected.to_s] != mismatch
    puts [path.to_s, errors.map { |d| [d.diagnostic_code, d.location.source, d.full_message] }].inspect
  end

  def self.incremental(project, target, paths)
    service = Steep::Services::TypeCheckService.new(project: project)
    change = Steep::Services::ContentChange
    changes = paths.to_h { |path| [path, [change.string(project.absolute_path(path).read)]] }
    service.update(changes: changes)
    path = Pathname("lib/formatter.rb")
    verify(service.typecheck_source(path: path, target: target), path, %w[::Integer ::String])
    original_body = project.absolute_path(path).read
    fixed = original_body.sub("; value;", "; value.to_s;")
    check_range_edits(service, target, path, original_body, fixed)
    service.update(changes: {path => [change.string(fixed)]})
    verify(service.typecheck_source(path: path, target: target), path, nil)

    signature = Pathname("sig/formatter.rbs")
    original = project.absolute_path(signature).read
    service.update(changes: {signature => [change.string(original.sub("-> String", "-> Integer"))]})
    file = service.typecheck_source(path: path, target: target)
    verify(file, path, %w[::String ::Integer])
    raise unless file.content == fixed
    service.update(changes: {signature => [change.string(original)]})
    verify(service.typecheck_source(path: path, target: target), path, nil)
    good = Pathname("lib/sub/good.rb")
    verify(service.typecheck_source(path: good, target: target), good, nil)
    return unless defined?(Steep::Diagnostic::Signature)

    check_signature_errors(service, target, signature, original, path)
  end

  def self.check_range_edits(service, target, path, original, fixed)
    change = Steep::Services::ContentChange
    # Each edit is relative to the result of the previous one.
    start = {line: 0, character: 0}
    point = {line: 1, character: original.index("; value;") + "; value".size}
    prefix = "# 日本語😺\n"
    edits = change.from_lsp([
      {range: {start: start, end: start}, text: prefix},
      {range: {start: point, end: point}, text: ".to_s"}
    ])
    service.update(changes: {path => edits})
    file = service.typecheck_source(path: path, target: target)
    raise unless file.content == prefix + fixed
    verify(file, path, nil)

    # Remove the header across a line boundary, then replace the whole file.
    edits = change.from_lsp([{range: {start: start, end: {line: 1, character: 0}}, text: ""}])
    service.update(changes: {path => edits})
    raise unless service.source_files.fetch(path).content == fixed
    service.update(changes: {path => change.from_lsp([{text: original}])})
    verify(service.typecheck_source(path: path, target: target), path, %w[::Integer ::String])
    raise unless service.source_files.fetch(path).content == original
  end

  def self.check_signature_errors(service, target, signature, original, path)
    change = Steep::Services::ContentChange
    signatures = service.signature_services.fetch(target.name)
    [
      [original.sub("-> String", "-> )"), "RBS::SyntaxError", Steep::Services::SignatureService::SyntaxErrorStatus],
      [original.sub("< Object", "< MissingParent"), "RBS::UnknownTypeName", Steep::Services::SignatureService::AncestorErrorStatus]
    ].each do |broken, code, status|
      service.update(changes: {signature => [change.string(broken)]})
      errors = service.signature_diagnostics.fetch(signature)
      render(signature, broken, errors) if defined?(Steep::Drivers::DiagnosticPrinter)
      puts [signatures.status.class.name, errors.map { |d| [d.diagnostic_code, d.location.source, d.full_message] }].inspect
      # Both targets see the shared signature. The aggregate keeps both errors.
      service.signature_services.each_value do |entry|
        raise unless entry.status.is_a?(status) && entry.status.diagnostics.map(&:diagnostic_code) == [code]
      end
      raise unless errors.map(&:diagnostic_code) == [code] * service.signature_services.size
      service.update(changes: {signature => [change.string(original)]})
      raise unless signatures.status.is_a?(Steep::Services::SignatureService::LoadedStatus)
      raise unless service.signature_diagnostics.fetch(signature).empty?
      verify(service.typecheck_source(path: path, target: target), path, nil)
    end

    return unless defined?(Steep::Signature::Validator)

    [
      [original.sub("-> String", "-> MissingResult"), ["RBS::UnknownTypeName"]],
      [original.sub("-> String", "-> Array[String, Integer]"), ["RBS::InvalidTypeApplication"]],
      [original, []]
    ].each do |content, codes|
      service.update(changes: {signature => [change.string(content)]})
      raise unless signatures.status.is_a?(Steep::Services::SignatureService::LoadedStatus)
      service.validate_signature(path: signature, target: target)
      errors = service.signature_diagnostics.fetch(signature)
      render(signature, content, errors) if defined?(Steep::Drivers::DiagnosticPrinter)
      puts errors.map { |d| [d.diagnostic_code, d.location.source, d.full_message] }.inspect
      raise errors.map(&:diagnostic_code).inspect unless errors.map(&:diagnostic_code) == codes
    end
    verify(service.typecheck_source(path: path, target: target), path, nil)
  end

  def self.render(path, content, errors)
    buffer = RBS::Buffer.new(name: path, content: content)
    formatter = Steep::Diagnostic::LSPFormatter.new
    errors.each do |error|
      diagnostic = formatter.format(error)
      raise unless diagnostic.fetch(:code) == error.diagnostic_code && diagnostic.fetch(:severity) == 1
      %w[code github].each do |style|
        printer = Steep::Drivers::DiagnosticPrinter.new(stdout: $stdout, buffer: buffer, formatter: style)
        printer.print(diagnostic)
        puts
      end
    end
  end
end
