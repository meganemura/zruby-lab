require "steep"
require "socket"

transport = LanguageServer::Protocol::Transport::Io
input, output = IO.pipe
worker = Steep::Server::WorkerProcess.new(
  reader: transport::Reader.new(input), writer: transport::Writer.new(output),
  stderr: nil, wait_thread: Thread.current, name: "probe"
)
request = { id: 1, method: "check", params: { paths: ["日本語.rb"], flags: [true, false, nil, 2.5] } }
worker << request
worker << { id: 1, result: nil }
# The reader decodes arbitrary JSON before a caller validates the envelope.
output.write("Content-Length: 3\r\n\r\n[1]")
output.close
messages = []
worker.read { |message| messages << message }
input.close
raise unless messages == [request.merge(jsonrpc: "2.0"), { id: 1, result: nil, jsonrpc: "2.0" }, [1]]

server, client = UNIXSocket.pair
session = Steep::Server::CommandSocket::Session.new(server)
session.write(request)
session.close
session.write(request)
received = []
transport::Reader.new(client).read { |message| received << message }
client.close
raise unless received == [request.merge(jsonrpc: "2.0")]

server, client = UNIXSocket.pair
session = Steep::Server::CommandSocket::Session.new(server)
client.close
session.write(request)
raise unless server.closed?
session.close

helper = Object.new.extend(Steep::Drivers::Utils::DriverHelper)
input, output = IO.pipe
reader = transport::Reader.new(input)
writer = transport::Writer.new(output)
writer.write({ id: "before", result: 1 })
writer.write({ method: "progress" })
writer.write({ id: "target", result: nil })
writer.write({ id: "skip", result: false })
writer.write({ id: "next", result: 2 })
writer.write({ id: "wrong", result: 3 })
writer.write({ id: "last", result: 4 })
writer.close

seen = []
reply = helper.wait_for_response_id(reader: reader, id: "target") { |msg| seen << (msg[:id] || msg[:method]) }
raise unless seen == ["before", "progress"]
raise unless reply == { id: "target", result: nil, jsonrpc: "2.0" }
matched = helper.wait_for_message(reader: reader) { |msg| msg[:id] == "next" }
raise unless matched[:result] == 2
begin
  helper.wait_for_response_id(reader: reader, id: "last", unknown_responses: :raise)
  raise "missing error for unrelated response"
rescue RuntimeError => error
  raise unless error.message.start_with?("Unexpected message:") && error.message.include?("wrong")
end
raise unless helper.wait_for_response_id(reader: reader, id: "last")[:result] == 4
raise unless helper.wait_for_response_id(reader: reader, id: "absent").nil?
raise unless helper.wait_for_message(reader: reader) { true }.nil?
reader.close

daemon = Steep::Daemon::Server.allocate
paths = %w[/created.rb /changed.rb /deleted.rb]
changes = daemon.send(:build_lsp_changes, paths, [paths.first], [paths.last])
raise unless changes == [
  { uri: "file:///created.rb", type: 1 },
  { uri: "file:///changed.rb", type: 2 },
  { uri: "file:///deleted.rb", type: 3 }
]
input, output = IO.pipe
reader = transport::Reader.new(input)
writer = transport::Writer.new(output)
writer.write({ method: "notice" })
writer.write({ id: "before", result: 1 })
writer.write({ id: "match", result: false })
writer.close
raise unless daemon.send(:read_one_message, reader)[:method] == "notice"
raise unless daemon.send(:wait_for_response, reader, "match") == { id: "match", result: false, jsonrpc: "2.0" }
raise unless daemon.send(:wait_for_response, reader, "missing").nil?
raise unless daemon.send(:read_one_message, reader).nil?
reader.close
