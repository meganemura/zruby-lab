module WireProbe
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
