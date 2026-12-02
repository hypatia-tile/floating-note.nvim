package.path = vim.fn.getcwd() .. "/tests/?.lua;" .. package.path
local h = require("helpers")
local fn = require("floating-note")

local function maparg(key)
  return vim.fn.maparg(key, "n", false, true)
end

describe("keymaps", function()
  local dir, messages, restore

  before_each(function()
    dir = h.tempdir()
    messages, restore = h.capture_notify()
  end)

  after_each(function()
    restore()
    fn.setup()
    h.reset(dir)
  end)

  it("maps each note with a key to its toggle, with a description", function()
    fn.setup({ notes = { a = { path = dir .. "/a.md", key = "<Space>xa" }, b = { path = dir .. "/b.md" } } })
    local map = maparg("<Space>xa")
    assert.are.equal("floating-note: toggle a", map.desc)
    vim.api.nvim_feedkeys(vim.keycode("<Space>xa"), "x", false)
    assert.are.equal(1, #h.floats())
    assert.are.equal(dir .. "/a.md", vim.api.nvim_buf_get_name(0))
  end)

  it("creates no mapping for notes without a key", function()
    local before = #vim.api.nvim_get_keymap("n")
    fn.setup({ notes = { b = { path = dir .. "/b.md" } } })
    assert.are.equal(before, #vim.api.nvim_get_keymap("n"))
  end)

  it("defines no mappings for a bare setup()", function()
    local before = #vim.api.nvim_get_keymap("n")
    fn.setup()
    assert.are.equal(before, #vim.api.nvim_get_keymap("n"))
  end)

  it("removes mappings from the previous setup() call", function()
    fn.setup({ notes = { a = { path = dir .. "/a.md", key = "<Space>xa" } } })
    fn.setup({ notes = { b = { path = dir .. "/b.md", key = "<Space>xb" } } })
    assert.are.same({}, maparg("<Space>xa"))
    assert.are.equal("floating-note: toggle b", maparg("<Space>xb").desc)
  end)

  it("leaves a key the user remapped since alone", function()
    fn.setup({ notes = { a = { path = dir .. "/a.md", key = "<Space>xa" } } })
    vim.keymap.set("n", "<Space>xa", "<Nop>", { desc = "mine" })
    fn.setup()
    assert.are.equal("mine", maparg("<Space>xa").desc)
    vim.keymap.del("n", "<Space>xa")
  end)

  it("keeps the previous mappings when the new configuration is invalid", function()
    fn.setup({ notes = { a = { path = dir .. "/a.md", key = "<Space>xa" } } })
    fn.setup({ notes = { b = { path = 1 } } })
    assert.are.equal("floating-note: toggle a", maparg("<Space>xa").desc)
  end)
end)

describe(":FloatingNote", function()
  local dir, messages, restore, select

  before_each(function()
    dir = h.tempdir()
    messages, restore = h.capture_notify()
    select = vim.ui.select
    fn.setup({ notes = { alpha = { path = dir .. "/a.md" }, beta = { path = dir .. "/b.md" } } })
  end)

  after_each(function()
    vim.ui.select = select
    restore()
    h.reset(dir)
  end)

  it("toggles the named note", function()
    vim.cmd("FloatingNote beta")
    assert.are.equal(dir .. "/b.md", vim.api.nvim_buf_get_name(0))
    vim.cmd("FloatingNote beta")
    assert.are.equal(0, #h.floats())
  end)

  it("reports an unknown name", function()
    vim.cmd("FloatingNote gamma")
    assert.are.equal(1, #messages)
    assert.matches("alpha, beta", messages[1].msg)
  end)

  it("completes note names", function()
    assert.are.same({ "alpha", "beta" }, vim.fn.getcompletion("FloatingNote ", "cmdline"))
    assert.are.same({ "beta" }, vim.fn.getcompletion("FloatingNote b", "cmdline"))
  end)

  it("offers the notes through vim.ui.select without an argument", function()
    local offered
    vim.ui.select = function(items, _, on_choice)
      offered = items
      on_choice("alpha")
    end
    vim.cmd("FloatingNote")
    assert.are.same({ "alpha", "beta" }, offered)
    assert.are.equal(dir .. "/a.md", vim.api.nvim_buf_get_name(0))
  end)

  it("does nothing when the selection is cancelled", function()
    vim.ui.select = function(_, _, on_choice)
      on_choice(nil)
    end
    vim.cmd("FloatingNote")
    assert.are.equal(0, #h.floats())
    assert.are.same({}, messages)
  end)
end)

describe("presets.diary", function()
  local env, date

  before_each(function()
    env = vim.env.NVIM_FLOATING_MEMO_DIR
    date = os.date
    os.date = function(fmt, t)
      if fmt == "%Y-%m-%d" and t == nil then
        return "2026-03-04"
      end
      return date(fmt, t)
    end
  end)

  after_each(function()
    vim.env.NVIM_FLOATING_MEMO_DIR = env
    os.date = date
    require("floating-note.config").reset()
  end)

  it("resolves to $NVIM_FLOATING_MEMO_DIR/diary/YYYY-MM-DD.md", function()
    vim.env.NVIM_FLOATING_MEMO_DIR = "/notes"
    assert.are.equal("/notes/diary/2026-03-04.md", fn.presets.diary.path())
  end)

  it("falls back to stdpath('data') when the variable is unset", function()
    vim.env.NVIM_FLOATING_MEMO_DIR = nil
    local expected = vim.fs.joinpath(vim.fn.stdpath("data"), "floating-note", "diary", "2026-03-04.md")
    assert.are.equal(expected, fn.presets.diary.path())
    vim.env.NVIM_FLOATING_MEMO_DIR = ""
    assert.are.equal(expected, fn.presets.diary.path())
  end)

  it("works as a note, with a key added", function()
    vim.env.NVIM_FLOATING_MEMO_DIR = "/notes"
    fn.setup({ notes = { diary = vim.tbl_extend("force", fn.presets.diary, { key = "<Space>xd" }) } })
    local config = require("floating-note.config")
    assert.are.equal("/notes/diary/2026-03-04.md", config.resolve_path("diary"))
    assert.are.equal("floating-note: toggle diary", maparg("<Space>xd").desc)
    fn.setup()
  end)
end)
