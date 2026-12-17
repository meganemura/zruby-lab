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
