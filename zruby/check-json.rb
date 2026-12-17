require "json"

# State.from_state recognizes actual hashes and states, not hash coercions.
class JsonOptions
  def to_hash
    raise "unexpected implicit hash conversion"
  end
end

options = { ascii_only: true }
state = JSON::State.new(options)
raise unless JSON::State.from_state(state).equal?(state)
raise unless "名".to_json(options) == '"\u540d"' && "名".to_json(state) == '"\u540d"'
[nil, false, 1, "ignored", JsonOptions.new].each do |arg|
  raise unless "名".to_json(arg) == '"名"'
  raise if JSON::State.from_state(arg).ascii_only?
end
