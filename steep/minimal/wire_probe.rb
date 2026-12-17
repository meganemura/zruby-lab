module WireProbe
  def self.response_keys(driver, reader)
    reply = driver.wait_for_response_id(reader: reader, id: "target")
    reply&.keys
  end

  def self.configure(master)
    master.assign_initialize_params(Steep::Drivers::Utils::DriverHelper::DEFAULT_CLI_LSP_INITIALIZE_PARAMS)
    master.assign_initialize_params({ capabilities: { window: { workDoneProgress: true } } })
  end

  def self.receive(handler)
    handler.process_response({ id: "worker", result: false })
  end

  def self.progress(sender)
    sender.call({ method: "$/progress", params: { token: "task", value: { kind: "report", percentage: 60 } } })
  end

  def self.enqueue(worker)
    worker.queue << "work"
  end

  def self.transport(worker, session)
    worker << { id: 1, method: "check", params: { paths: ["a.rb"] } }
    session.write({ id: 1, result: nil })
    worker.read do |message|
      message.upcase if message.is_a?(String)
    end
  end

  def self.decode
    Steep::Server::TypeCheckDatabase::Entry.from_wire(["::Worker", 0, 1, 2, 1, 8])
  end

  def self.query
    request = Steep::Server::CustomMethods::Query__Diagnostics.request("query", {paths: nil})
    request[:id].upcase
  end
end
