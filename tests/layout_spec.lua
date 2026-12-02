local layout = require("floating-note.layout")

local editor = { columns = 100, lines = 50, top = 0, bottom = 2 }

describe("layout.compute", function()
  it("takes ratios of the free space", function()
    local g = layout.compute({ width = 0.5, height = 0.5 }, editor)
    assert.are.equal(50, g.width)
    assert.are.equal(24, g.height)
  end)

  it("takes absolute sizes as they are", function()
    local g = layout.compute({ width = 40, height = 10 }, editor)
    assert.are.equal(40, g.width)
    assert.are.equal(10, g.height)
  end)

  it("defaults to 80% when no size is given", function()
    local g = layout.compute({}, editor)
    assert.are.equal(80, g.width)
    assert.are.equal(38, g.height)
  end)

  it("floors fractional absolute sizes", function()
    local g = layout.compute({ width = 40.7, height = 10.2 }, editor)
    assert.are.equal(40, g.width)
    assert.are.equal(10, g.height)
  end)

  it("centres without a border", function()
    local g = layout.compute({ width = 40, height = 10 }, editor)
    assert.are.equal(30, g.col)
    assert.are.equal(19, g.row) -- (48 - 10) / 2
  end)

  it("centres the float including its border", function()
    local g = layout.compute({ width = 40, height = 10 }, editor, { x = 2, y = 2 })
    assert.are.equal(29, g.col) -- (100 - 42) / 2
    assert.are.equal(18, g.row) -- (48 - 12) / 2
  end)

  it("leaves room for the tabline at the top", function()
    local g = layout.compute({ width = 40, height = 10 }, { columns = 100, lines = 50, top = 1, bottom = 2 })
    assert.are.equal(1 + math.floor((47 - 10) / 2), g.row)
  end)

  it("clamps an oversized float so it fits with its border", function()
    local g = layout.compute({ width = 500, height = 500 }, editor, { x = 2, y = 2 })
    assert.are.equal(98, g.width)
    assert.are.equal(46, g.height)
    assert.are.equal(0, g.col)
    assert.are.equal(0, g.row)
    assert.is_true(g.col + g.width + 2 <= editor.columns)
    assert.is_true(g.row + g.height + 2 <= editor.lines - editor.bottom)
  end)

  it("keeps at least a 1x1 window in a tiny editor", function()
    local g = layout.compute({ width = 0.8, height = 0.8 }, { columns = 3, lines = 4, bottom = 2 }, { x = 2, y = 2 })
    assert.are.equal(1, g.width)
    assert.are.equal(1, g.height)
    assert.is_true(g.row >= 0 and g.col >= 0)
  end)

  it("survives an editor with no free lines", function()
    local g = layout.compute({}, { columns = 1, lines = 1, bottom = 2 }, { x = 2, y = 2 })
    assert.are.equal(1, g.width)
    assert.are.equal(1, g.height)
    assert.are.equal(0, g.row)
    assert.are.equal(0, g.col)
  end)

  it("does not call the Neovim API", function()
    local api = vim.api
    vim.api = setmetatable({}, { __index = function() error("vim.api used") end })
    local ok, err = pcall(layout.compute, { width = 0.5 }, editor, { x = 2, y = 2 })
    vim.api = api
    assert.is_true(ok, err)
  end)
end)
