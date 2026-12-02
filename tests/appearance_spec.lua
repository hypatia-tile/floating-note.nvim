package.path = vim.fn.getcwd() .. "/tests/?.lua;" .. package.path
local h = require("helpers")
local fn = require("floating-note")

local function title_text(cfg)
  local parts = {}
  for _, chunk in ipairs(cfg.title or {}) do
    table.insert(parts, chunk[1])
  end
  return table.concat(parts)
end

describe("appearance", function()
  local dir, messages, restore
  local columns, lines

  before_each(function()
    dir = h.tempdir()
    messages, restore = h.capture_notify()
    columns, lines = vim.o.columns, vim.o.lines
    vim.o.columns, vim.o.lines = 100, 40
    vim.o.cmdheight, vim.o.laststatus, vim.o.showtabline = 1, 2, 1
  end)

  after_each(function()
    restore()
    h.reset(dir)
    vim.o.columns, vim.o.lines = columns, lines
  end)

  it("uses the defaults: rounded border, centred title, the note's name", function()
    fn.setup({ notes = { todo = { path = dir .. "/t.md" } } })
    fn.toggle("todo")
    local cfg = vim.api.nvim_win_get_config(0)
    assert.are.equal(" todo ", title_text(cfg))
    assert.are.equal("center", cfg.title_pos)
    assert.are.equal("╭", cfg.border[1])
    assert.are.equal(80, cfg.width)
    assert.is_true(vim.wo.wrap)
    assert.is_true(vim.wo.linebreak)
    assert.is_false(vim.wo.number)
    assert.are.same({}, messages)
  end)

  it("applies border, title_pos, title and wo from the effective options", function()
    fn.setup({
      window = { border = "single", wo = { cursorline = true } },
      notes = {
        todo = {
          path = dir .. "/t.md",
          title = "Todo",
          window = { title_pos = "left", wo = { wrap = false } },
        },
      },
    })
    fn.toggle("todo")
    local cfg = vim.api.nvim_win_get_config(0)
    assert.are.equal("┌", cfg.border[1])
    assert.are.equal("left", cfg.title_pos)
    assert.are.equal(" Todo ", title_text(cfg))
    assert.is_true(vim.wo.cursorline)
    assert.is_false(vim.wo.wrap)
    assert.is_true(vim.wo.linebreak)
  end)

  it("opens without a title when there is no border", function()
    fn.setup({ notes = { todo = { path = dir .. "/t.md", window = { border = "none" } } } })
    fn.toggle("todo")
    assert.are.same({}, messages)
    assert.are.equal("", title_text(vim.api.nvim_win_get_config(0)))
  end)

  it("keeps window options from leaking into other windows", function()
    fn.setup({ notes = { todo = { path = dir .. "/t.md", window = { wo = { cursorline = true, number = true } } } } })
    fn.toggle("todo")
    assert.is_true(vim.wo.cursorline)
    vim.cmd("wincmd p")
    assert.is_false(vim.wo.cursorline)
    vim.cmd("new")
    assert.is_false(vim.wo.cursorline)
    assert.is_false(vim.wo.number)
    assert.is_false(vim.go.cursorline)
  end)

  it("applies the new note's size, title and options on a swap", function()
    fn.setup({
      notes = {
        a = { path = dir .. "/a.md", window = { width = 40, height = 10, wo = { cursorline = true } } },
        b = { path = dir .. "/b.md", title = "Bee", window = { width = 0.5, height = 0.5, border = "single" } },
      },
    })
    fn.toggle("a")
    local win = vim.api.nvim_get_current_win()
    fn.toggle("b")
    assert.are.equal(win, vim.api.nvim_get_current_win())
    local cfg = vim.api.nvim_win_get_config(win)
    assert.are.equal(50, cfg.width)
    assert.are.equal(19, cfg.height) -- 0.5 of (40 - cmdheight - statusline)
    assert.are.equal(" Bee ", title_text(cfg))
    assert.are.equal("┌", cfg.border[1])
    assert.is_false(vim.wo[win].cursorline)
    assert.is_false(vim.wo[win].number)
    assert.is_true(vim.wo[win].wrap)
  end)

  it("centres the float in the space left by the command line and status line", function()
    fn.setup({ notes = { a = { path = dir .. "/a.md", window = { width = 40, height = 10 } } } })
    fn.toggle("a")
    local pos = vim.api.nvim_win_get_position(0)
    -- Free lines: 40 - 1 - 1 = 38; outer height 12; outer col 29.
    assert.are.equal(13, pos[1])
    assert.are.equal(29, pos[2])
  end)

  it("resizes and recentres an open float on VimResized", function()
    fn.setup({ notes = { a = { path = dir .. "/a.md" } } })
    fn.toggle("a")
    vim.o.columns, vim.o.lines = 60, 30
    vim.api.nvim_exec_autocmds("VimResized", {})
    local cfg = vim.api.nvim_win_get_config(0)
    assert.are.equal(48, cfg.width)
    assert.are.equal(22, cfg.height) -- 0.8 of 28
    local pos = vim.api.nvim_win_get_position(0)
    assert.are.equal(5, pos[2]) -- (60 - 50) / 2
  end)

  it("fits a float larger than the editor", function()
    fn.setup({ notes = { a = { path = dir .. "/a.md", window = { width = 500, height = 500 } } } })
    fn.toggle("a")
    local cfg = vim.api.nvim_win_get_config(0)
    assert.are.equal(98, cfg.width)
    assert.are.equal(36, cfg.height)
  end)
end)
