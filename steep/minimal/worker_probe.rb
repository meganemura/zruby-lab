require "steep"
require "timeout"

# Keep the first job running until BaseWorker closes the queue. The second
# job must still be pending when the reader sees exit or end of input.
class ShutdownProbe < Steep::Server::BaseWorker
  attr_reader :finished

  def initialize(**options)
    super
    @queue = Queue.new
    @started = Queue.new
    @finished = []
  end

  def handle_request(request)
    @queue << request.fetch(:id)
    @started.pop if request[:id] == "first"
  end

  def handle_job(job)
    @started << true
    Thread.pass until @queue.closed?
    @finished << job
  end
end

transport = LanguageServer::Protocol::Transport::Io
project = Steep::Project.new(steepfile_path: Pathname.pwd + "Steepfile")
[true, false].each do |explicit|
  input, output = IO.pipe
  writer = transport::Writer.new(output)
  reader = transport::Reader.new(input)
  worker = ShutdownProbe.new(project: project, reader: reader, writer: writer)
  writer.write({ method: "work", id: "first" })
  writer.write({ method: "work", id: "pending" })
  writer.write({ method: "exit" }) if explicit
  writer.close
  Timeout.timeout(10) { worker.run }
  raise unless worker.skip_job? && worker.queue.closed? && worker.queue.empty?
  raise unless worker.finished == ["first"]
  reader.close
end

master = Steep::Server::Master
controller = master::ResultController.new
callbacks = []
first = master::ResultHandler.new(request: { id: "first", method: "check", params: nil })
second = master::ResultHandler.new(request: { id: "second", method: "check", params: nil })
group = controller.request_group do |pending|
  pending << first
  pending << second
  pending.on_completion { |handlers| callbacks << handlers.map(&:result) }
end
controller << group
raise if controller.process_response({ id: 0, result: nil })
raise unless controller.process_response({ id: "second", result: false })
raise unless second.completed? && second.result == false
raise unless callbacks.empty? && !group.completed?
raise unless controller.process_response({ id: "first", error: { code: -32603, message: "failed" } })
raise unless first.completed? && first.result.nil? && first.response[:error][:code] == -32603
raise unless callbacks == [[nil, false]] && controller.handlers.empty?
raise if controller.process_response({ id: "first", result: true })
