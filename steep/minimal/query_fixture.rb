require "digest/md5"
require "json"
require "socket"
require "tmpdir"
require "timeout"
require "open3"

# Exercise the actual CLI against an isolated peer with deterministic replies.
module QueryFixture
  def self.run(command, env)
    Dir.mktmpdir("query") do |dir|
      env = env.merge("TMPDIR" => dir)
      socket_dir = File.join(dir, "steep-server")
      Dir.mkdir(socket_dir)
      socket = File.join(socket_dir, "steep-#{Digest::MD5.hexdigest(dir)[0, 8]}.sock")
      path = File.join(dir, "demo.rb")
      File.write(path, "class Demo; end\n")
      uri = "file://#{path}"
      entry = { uri: uri, diagnostics: nil }
      position = { line: 0, character: 0 }
      diagnostics = [{ range: { start: position, end: position }, severity: 1, message: "型エラー" }]
      server = UNIXServer.new(socket)
      begin
        cases = [
          [["diagnostics", "demo.rb"], "$/steep/query/diagnostics", { paths: [path] }, [entry], { path: "demo.rb", diagnostics: nil }],
          [["diagnostics"], "$/steep/query/diagnostics", { paths: nil },
           [{ uri: uri, diagnostics: diagnostics }], { path: "demo.rb", diagnostics: diagnostics }],
          [["definition", "Demo"], "$/steep/query/definition", { name: "Demo" }, [], { name: "Demo", result: [] }],
          [["hover", "demo.rb:1:3"], "textDocument/hover", { textDocument: { uri: uri }, position: { line: 0, character: 2 } },
           nil, { file: "demo.rb", line: 1, column: 3, result: nil }]
        ]
        cases.each do |args, method, params, result, expected|
          peer = Thread.new do
            server.accept.close # Daemon.running?
            client = server.accept
            begin
              headers = client.gets("\r\n\r\n")
              message = JSON.parse(client.read(Integer(headers[/Content-Length: (\d+)/, 1])), symbolize_names: true)
              id = message.fetch(:id)
              raise unless id.is_a?(String) && !id.empty?
              raise unless message == { id: id, method: method, params: params, jsonrpc: "2.0" }
              body = JSON.generate(jsonrpc: "2.0", id: id, result: result)
              client.write("Content-Length: #{body.bytesize}\r\n\r\n#{body}")
            ensure
              client.close
            end
          end
          begin
            out, err, status = Open3.capture3(env, "timeout", "60", *command, "query", *args, chdir: dir)
            raise "#{args} #{status} #{err} #{out}" unless status.success? && err.empty? && out == (expected ? JSON.generate(expected) + "\n" : "")
            Timeout.timeout(5) { peer.value }
          ensure
            peer.kill.join
          end
        end
      ensure
        server.close
      end
      File.unlink(socket)
      out, err, status = Open3.capture3(env, "timeout", "60", *command, "query", "diagnostics", chdir: dir)
      expected = "Error: Steep server is not running. Start it with `steep server start` or `steep langserver`.\n"
      raise "unexpected offline result #{status} #{err} #{out}" unless status.exitstatus == 1 && err == expected && out.empty?
    end
  end
end
