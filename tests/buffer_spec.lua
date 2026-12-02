local buffer = require("floating-note.buffer")

local function read(path)
  local f = assert(io.open(path, "r"))
  local s = f:read("*a")
  f:close()
  return s
end

local function write(path, s)
  local f = assert(io.open(path, "w"))
  f:write(s)
  f:close()
end

describe("buffer", function()
  local dir
  local notify = vim.notify
  local messages

  before_each(function()
    dir = vim.fn.tempname()
    vim.fn.mkdir(dir, "p")
    dir = vim.fn.resolve(dir)
    messages = {}
    vim.notify = function(msg, level)
      table.insert(messages, { msg = msg, level = level })
    end
  end)

  after_each(function()
    vim.notify = notify
    vim.cmd("silent! %bwipeout!")
    vim.fn.system({ "chmod", "-R", "u+w", dir })
    vim.fn.delete(dir, "rf")
  end)

  it("creates a normal file buffer for a file that does not exist yet", function()
    local path = dir .. "/new.md"
    local buf = buffer.get(path)
    assert.are.equal(path, vim.api.nvim_buf_get_name(buf))
    assert.are.equal("", vim.bo[buf].buftype)
    assert.is_true(vim.api.nvim_buf_is_loaded(buf))
    assert.are.equal(0, vim.fn.filereadable(path))
  end)

  it("loads an existing file", function()
    local path = dir .. "/old.md"
    write(path, "hello\nworld\n")
    local buf = buffer.get(path)
    assert.are.same({ "hello", "world" }, vim.api.nvim_buf_get_lines(buf, 0, -1, false))
  end)

  it("applies the same options to new and existing files", function()
    local existing = dir .. "/old.md"
    write(existing, "x\n")
    for _, path in ipairs({ existing, dir .. "/new.md" }) do
      local buf = buffer.get(path)
      assert.are.equal("", vim.bo[buf].buftype)
      assert.are.equal("hide", vim.bo[buf].bufhidden)
      assert.is_false(vim.bo[buf].swapfile)
      assert.is_true(vim.bo[buf].buflisted)
      assert.are.equal("markdown", vim.bo[buf].filetype)
    end
  end)

  it("returns the same buffer for the same path", function()
    local path = dir .. "/a.md"
    assert.are.equal(buffer.get(path), buffer.get(path))
  end)

  it("finds the buffer through a symlinked directory", function()
    local real = dir .. "/real"
    vim.fn.mkdir(real, "p")
    local link = dir .. "/link"
    assert((vim.uv or vim.loop).fs_symlink(real, link))
    local a = buffer.get(link .. "/a.md")
    local b = buffer.get(real .. "/a.md")
    assert.are.equal(a, b)
    assert.are.equal(real .. "/a.md", vim.api.nvim_buf_get_name(a))
  end)

  it("reuses a buffer the user opened for the same file", function()
    local path = dir .. "/a.md"
    vim.cmd.edit(vim.fn.fnameescape(path))
    assert.are.equal(vim.api.nvim_get_current_buf(), buffer.get(path))
  end)

  it("never returns a buffer whose name only resembles the path", function()
    local path = dir .. "/a.md"
    local lookalikes = {}
    for _, name in ipairs({ path .. ".bak", dir .. "/xa.md", dir .. "/sub/a.md" }) do
      table.insert(lookalikes, vim.fn.bufadd(name))
    end
    local buf = buffer.get(path)
    assert.are.equal(path, vim.api.nvim_buf_get_name(buf))
    for _, other in ipairs(lookalikes) do
      assert.are_not.equal(other, buf)
    end
  end)

  it("creates missing parent directories on save", function()
    local path = dir .. "/deep/er/a.md"
    local buf = buffer.get(path)
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, { "note" })
    assert.is_true(buffer.save(buf))
    assert.are.equal("note\n", read(path))
    assert.is_false(vim.bo[buf].modified)
  end)

  it("does not write an unmodified buffer", function()
    local path = dir .. "/a.md"
    local buf = buffer.get(path)
    assert.is_true(buffer.save(buf))
    assert.are.equal(0, vim.fn.filereadable(path))

    write(path, "x\n")
    vim.cmd("silent! %bwipeout!")
    buf = buffer.get(path)
    local before = vim.fn.getftime(path)
    vim.fn.setfperm(path, "r--r--r--")
    assert.is_true(buffer.save(buf))
    assert.are.equal(before, vim.fn.getftime(path))
    assert.are.same({}, messages)
  end)

  it("reports a path that cannot be written without raising", function()
    vim.fn.setfperm(dir, "r-xr-xr-x")
    local path = dir .. "/sub/a.md"
    local buf = buffer.get(path)
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, { "note" })
    local ok = buffer.save(buf)
    assert.is_false(ok)
    assert.are.equal(1, #messages)
    assert.are.equal(vim.log.levels.ERROR, messages[1].level)
    assert.matches("floating%-note", messages[1].msg)
  end)

  it("reports a read-only file without raising", function()
    local path = dir .. "/ro.md"
    write(path, "x\n")
    vim.fn.setfperm(path, "r--r--r--")
    local buf = buffer.get(path)
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, { "changed" })
    assert.is_false(buffer.save(buf))
    assert.are.equal(1, #messages)
    assert.are.equal(vim.log.levels.ERROR, messages[1].level)
  end)
end)
