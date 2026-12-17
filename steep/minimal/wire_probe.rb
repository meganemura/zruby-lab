module WireProbe
  def self.decode
    Steep::Server::TypeCheckDatabase::Entry.from_wire(["::Worker", 0, 1, 2, 1, 8])
  end

  def self.query
    request = Steep::Server::CustomMethods::Query__Diagnostics.request("query", {paths: nil})
    request[:id].upcase
  end
end
