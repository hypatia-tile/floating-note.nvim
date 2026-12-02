package.path = vim.fn.getcwd() .. "/tests/?.lua;" .. package.path
local h = require("helpers")
local fn = require("floating-note")

describe("autosave", function()
  local dir, messages, restore, a, b

  local function type_into_float(text)
    vim.api.nvim_buf_set_lines(0, 0, -1, false, { text })
  end

  before_each(function()
    dir = h.tempdir()
    a, b = dir .. "/sub/a.md", dir .. "/b.md"
    messages, restore = h.capture_notify()
    fn.setup({ notes = { a = { path = a }, b = { path = b } } })
  end)

  after_each(function()
    restore()
    h.reset(dir)
  end)

  it("writes a modified note when the float is toggled closed", function()
    fn.toggle("a")
    type_into_float("hello")
    fn.toggle("a")
    assert.are.equal("hello\n", h.read(a))
  end)

  it("writes a modified note when the float is closed with close()", function()
    fn.toggle("a")
    type_into_float("hello")
    fn.close()
    assert.are.equal("hello\n", h.read(a))
  end)

  it("writes a modified note when the float is closed with :q", function()
    fn.toggle("a")
    type_into_float("hello")
    vim.cmd("quit")
    assert.are.equal("hello\n", h.read(a))
  end)

  it("writes a modified note when the float swaps to another note", function()
    fn.toggle("a")
    type_into_float("hello")
    fn.toggle("b")
    assert.are.equal("hello\n", h.read(a))
  end)

  it("writes a modified note when focus leaves the float", function()
    fn.toggle("a")
    type_into_float("hello")
    vim.cmd("wincmd p")
    assert.are.equal("hello\n", h.read(a))
    assert.are.equal(1, #h.floats())
  end)

  it("writes modified notes when Neovim exits", function()
    fn.toggle("a")
    type_into_float("hello")
    vim.api.nvim_exec_autocmds("VimLeavePre", {})
    assert.are.equal("hello\n", h.read(a))
  end)

  it("writes modified notes before :qa checks for unsaved buffers", function()
    fn.toggle("a")
    type_into_float("hello")
    vim.api.nvim_exec_autocmds("QuitPre", {})
    assert.are.equal("hello\n", h.read(a))
  end)

  it("does not create a file for an untouched new note", function()
    fn.toggle("a")
    vim.cmd("wincmd p")
    fn.toggle("a")
    fn.toggle("a")
    fn.toggle("b")
    fn.close()
    vim.api.nvim_exec_autocmds("VimLeavePre", {})
    assert.is_nil(h.read(a))
    assert.is_nil(h.read(b))
    assert.are.same({}, messages)
  end)

  it("does not rewrite an unmodified existing note", function()
    h.write(b, "kept\n")
    vim.fn.setfperm(b, "r--r--r--")
    fn.toggle("b")
    fn.toggle("b")
    vim.api.nvim_exec_autocmds("VimLeavePre", {})
    assert.are.equal("kept\n", h.read(b))
    assert.are.same({}, messages)
  end)

  describe("with autosave = false", function()
    before_each(function()
      fn.setup({ notes = { a = { path = a }, b = { path = b } }, autosave = false })
    end)

    it("writes on none of the triggers", function()
      fn.toggle("a")
      type_into_float("hello")
      vim.cmd("wincmd p")
      fn.toggle("a")
      fn.toggle("b")
      fn.toggle("a")
      fn.toggle("a")
      vim.api.nvim_exec_autocmds("QuitPre", {})
      vim.api.nvim_exec_autocmds("VimLeavePre", {})
      assert.is_nil(h.read(a))
    end)

    it("leaves :w working", function()
      fn.toggle("a")
      type_into_float("hello")
      vim.fn.mkdir(vim.fs.dirname(a), "p")
      vim.cmd("silent write")
      assert.are.equal("hello\n", h.read(a))
    end)
  end)

  it("keeps one set of handlers across repeated setup() calls", function()
    for _ = 1, 3 do
      fn.setup({ notes = { a = { path = a } } })
    end
    local autocmds = vim.api.nvim_get_autocmds({ group = "floating-note" })
    local events = {}
    for _, au in ipairs(autocmds) do
      events[au.event] = (events[au.event] or 0) + 1
    end
    for event, count in pairs(events) do
      assert.are.equal(1, count, event)
    end
    assert.are.equal(1, events.WinLeave)
  end)

  it("removes the save handlers when setup() turns autosave off", function()
    fn.setup({ notes = { a = { path = a } }, autosave = false })
    local events = {}
    for _, au in ipairs(vim.api.nvim_get_autocmds({ group = "floating-note" })) do
      events[au.event] = true
    end
    assert.is_nil(events.WinLeave)
    assert.is_nil(events.WinClosed)
    assert.is_nil(events.VimLeavePre)
  end)
end)
