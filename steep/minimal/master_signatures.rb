module MasterSignatures
  INBOUND = "Hash[Symbol, WorkerProcess::decoded]"
  OUTBOUND = "Hash[Symbol, top]"

  STARTUP = <<~RBS
    type startup_options = {
      ?capabilities: {
        ?window: { ?workDoneProgress: bool },
        ?workspace: { ?didChangeWatchedFiles: { ?dynamicRegistration: bool } },
        ?textDocument: { ?publishDiagnostics: { ?relatedInformation: bool } }
      }
    }
  RBS

  # ReceiveMessageJob carries client and worker traffic. Narrow the payload
  # only after checking the source or the response envelope.
  def self.annotate(source)
    source.sub("process_response(job.message)", "process_response(\n                      job.message #: lsp_response\n                    )")
          .sub("process_message_from_worker(job.message, worker: job.source)",
               "received = job.message #: #{INBOUND}\n                        process_message_from_worker(received, worker: job.source)")
          .sub('if job.message[:method] == "exit"', "method = job.message[:method] #: String?\n                        if method == \"exit\"")
          .sub("method = message[:method]\n        id = message[:id]", "method = message[:method]\n        id = message[:id] #: String | Integer | nil")
          .sub("entry = @command_socket_mutex.synchronize { @command_socket_requests.delete(message[:id]) }",
               "id = message[:id] #: String | Integer | nil\n          entry = @command_socket_mutex.synchronize { @command_socket_requests.delete(id) }")
          .sub("return unless COMMAND_SOCKET_FORWARDED_NOTIFICATIONS.include?(message[:method].to_s)",
               "method = message[:method] #: String | Symbol\n        return unless COMMAND_SOCKET_FORWARDED_NOTIFICATIONS.include?(method.to_s)")
  end

  def self.refine(content)
    transport = "LanguageServer::Protocol::Transport::Io"
    params = "CustomMethods::TypeCheck__File::params?"
    response = "{ id: String | Integer, ?result: WorkerProcess::decoded, ?error: WorkerProcess::decoded }"
    content.sub("    class Master\n") { |line| line + STARTUP.lines.map { |type| "      #{type}" }.join }
           .sub("attr_reader initialize_params: Hash[Symbol, untyped]?", "attr_reader initialize_params: startup_options?")
           .sub("def assign_initialize_params: (untyped)", "def assign_initialize_params: (startup_options)")
           .sub("Array[LSPDiagnostic::json]", DatabaseSignatures::DIAGNOSTICS)
           .sub("reader: untyped, writer: untyped", "reader: #{transport}::Reader, writer: #{transport}::Writer")
           .sub("type lsp_request = { id: String, method: String, params: untyped }",
                "type lsp_request = { id: String, method: String, params: #{params} }")
           .sub("type lsp_response = { id: String, result: untyped }", "type lsp_response = #{response}")
           .sub("request: untyped", "request: lsp_request")
           .sub("def result: () -> untyped", "def result: () -> WorkerProcess::decoded")
           .sub("?params: untyped?", "?params: #{params}")
           .sub("WorkerProcess worker, untyped message", "WorkerProcess worker, #{INBOUND} message")
           .sub("process_message_from_worker: (untyped message", "process_message_from_worker: (#{INBOUND} message")
           .sub("process_command_socket_message: (untyped message", "process_command_socket_message: (#{INBOUND} message")
           .sub("forward_notification_to_command_sessions: (untyped message", "forward_notification_to_command_sessions: (#{OUTBOUND} message")
           .sub("write_message_to_client: (untyped message", "write_message_to_client: (#{OUTBOUND} message")
           .gsub("message: untyped", "message: #{OUTBOUND}")
  end
end
