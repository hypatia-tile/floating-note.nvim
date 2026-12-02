local floating_note = require("floating-note")

describe("floating-note", function()
  it("returns a table when required", function()
    assert.is_table(floating_note)
  end)
  it("exports setup as a function", function()
    assert.is_function(floating_note.setup)
  end)
  it("exports toggle and close", function()
    assert.is_function(floating_note.toggle)
    assert.is_function(floating_note.close)
  end)
  it("no longer exports toggle_note", function()
    assert.is_nil(floating_note.toggle_note)
  end)
end)

describe("setup", function()
  local notify = vim.notify
  local messages

  before_each(function()
    messages = {}
    vim.notify = function(msg, level)
      table.insert(messages, { msg = msg, level = level })
    end
  end)

  after_each(function()
    vim.notify = notify
    require("floating-note.config").reset()
  end)

  it("succeeds with no arguments", function()
    floating_note.setup()
    assert.are.same({}, messages)
  end)

  it("reports invalid input with an error notification naming the note", function()
    floating_note.setup({ notes = { todo = { path = 1 } } })
    assert.are.equal(1, #messages)
    assert.are.equal(vim.log.levels.ERROR, messages[1].level)
    assert.matches('"todo"', messages[1].msg)
  end)
end)
