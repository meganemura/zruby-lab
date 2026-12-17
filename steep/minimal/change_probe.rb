module ChangeProbe
  def self.edits
    Steep::Services::ContentChange.from_lsp([
      {text: "first"},
      {text: "second", range: nil},
      {
        text: "!",
        range: {start: {line: 0, character: 6}, end: {line: 0, character: 6}},
        rangeLength: 0
      }
    ])
  end
end
