---Window geometry. A pure function of the requested size and the editor's
---dimensions: no `vim.api` calls, so it is tested with plain numbers.
local M = {}

local DEFAULT_RATIO = 0.8

---@param x number|nil Ratio (0 < x < 1) or absolute size (x >= 1)
---@param total integer
---@return integer
local function size_part(x, total)
  if type(x) ~= "number" or x <= 0 then
    x = DEFAULT_RATIO
  end
  if x < 1 then
    return math.floor(total * x)
  end
  return math.floor(x)
end

local function clamp(x, lo, hi)
  return math.max(lo, math.min(x, hi))
end

---@class floating-note.Editor
---@field columns integer Total editor columns
---@field lines integer Total editor lines
---@field top? integer Lines taken at the top (tabline)
---@field bottom? integer Lines taken at the bottom (command line, status line)

---@class floating-note.Border
---@field x? integer Columns the border adds (left + right)
---@field y? integer Lines the border adds (top + bottom)

---@class floating-note.Geometry
---@field width integer Inner width
---@field height integer Inner height
---@field row integer Row of the outer top-left corner
---@field col integer Column of the outer top-left corner

---Size and centre a float in the space the editor leaves free.
---Ratios are taken of that free space. The result, border included, always
---fits; the inner size is at least 1x1.
---@param size {width?: number, height?: number}
---@param editor floating-note.Editor
---@param border? floating-note.Border
---@return floating-note.Geometry
function M.compute(size, editor, border)
  border = border or {}
  local bx, by = border.x or 0, border.y or 0
  local top, bottom = editor.top or 0, editor.bottom or 0

  local avail_w = math.max(1, editor.columns)
  local avail_h = math.max(1, editor.lines - top - bottom)

  local width = clamp(size_part(size.width, avail_w), 1, math.max(1, avail_w - bx))
  local height = clamp(size_part(size.height, avail_h), 1, math.max(1, avail_h - by))

  local col = math.max(0, math.floor((avail_w - width - bx) / 2))
  local row = top + math.max(0, math.floor((avail_h - height - by) / 2))

  return { width = width, height = height, row = row, col = col }
end

return M
