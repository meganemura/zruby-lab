require "steep"
require "json"

database = Steep::Server::TypeCheckDatabase.new
entry = Steep::Server::TypeCheckDatabase::Entry
messages = Steep::Server::CustomMethods
path = Pathname("lib/worker.rb")
uri = "file:///lib/worker.rb"
point = {line: 1, character: 2}
diagnostic = {message: "example", severity: 1, range: {start: point, end: point}}
wire = ["::Worker", 0, 1, 2, 1, 8]
source = {diagnostics: [diagnostic], entries: [wire], stats: nil}
reply = messages::TypeCheck__File.response("job", {source: source, signature: nil})
received = JSON.parse(JSON.generate(reply), symbolize_names: true)
raise unless received == {id: "job", result: {source: source, signature: nil}}
file = received.fetch(:result).fetch(:source)
entries = file.fetch(:entries).map { |row| entry.from_wire(row) }
raise unless entries.first.to_wire == wire && entries.first.role == :definition
database.update_source(path: path, target: :app, diagnostics: file.fetch(:diagnostics), entries: entries)
database.update_signature(path: path, target: :app, diagnostics: [diagnostic])
database.update_source(path: path, target: :app, diagnostics: nil, entries: nil)
raise unless database.definitions("::Worker").map(&:path) == [path]

query = messages::Query__Diagnostics
request = query.request("query", {paths: [uri]})
raise unless request == {method: "$/steep/query/diagnostics", id: "query", params: {paths: [uri]}}
reply = query.response(request.fetch(:id), [{uri: uri, diagnostics: database.diagnostics(path)}])
raise unless reply == {id: "query", result: [{uri: uri, diagnostics: [diagnostic]}]}

database.update_source(path: path, target: :app, diagnostics: [], entries: [])
raise unless database.definitions("::Worker").empty? && database.diagnostics(path) == [diagnostic]
database.remove(path)
raise if database.checked?(path) || database.paths.include?(path)
raise unless database.diagnostics(path).empty?
