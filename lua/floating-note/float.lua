---The one floating window the plugin owns. It is tracked by window id and
---never adopted from windows the plugin did not create.
local layout = require("floating-note.layout")

local M = {}

local state = {
  ---@type integer|nil
  win = nil,
  ---@type floating-note.WindowOpts|nil
  window = nil,
  ---@type string|nil
  title = nil,
  ---Every buffer this float has shown, for saving on exit.
  ---@type table<integer, true>
  bufs = {},
}

---Called with the buffer that is about to leave the float on a swap.
---@type fun(buf: integer)|nil
M.on_swap_out = nil

---@return integer|nil win The float, if it is still open
function M.win()
  if state.win and vim.api.nvim_win_is_valid(state.win) then
    return state.win
  end
  state.win = nil
end

---@return integer|nil buf The buffer the float shows, if it is open
function M.buf()
  local win = M.win()
  return win and vim.api.nvim_win_get_buf(win) or nil
end

---@return integer[] bufs Valid buffers the float has shown
function M.shown_bufs()
  local out = {}
  for buf in pairs(state.bufs) do
    if vim.api.nvim_buf_is_valid(buf) then
      table.insert(out, buf)
    else
      state.bufs[buf] = nil
    end
  end
  return out
end

---Columns and lines a border adds around the inner window.
---@param border any
---@return integer x, integer y, boolean has_top
local function border_cells(border)
  if border == nil or border == "none" or border == "" then
    return 0, 0, false
  end
  if border == "shadow" then
    return 1, 1, false
  end
  if type(border) == "table" then
    local n = #border
    if n == 0 then
      return 0, 0, false
    end
    -- Order: top-left, top, top-right, right, bottom-right, bottom,
    -- bottom-left, left; shorter lists repeat.
    local function edge(i)
      local c = border[(i - 1) % n + 1]
      if type(c) == "table" then
        c = c[1]
      end
      return (c and c ~= "") and 1 or 0
    end
    local top = edge(2)
    return edge(4) + edge(8), top + edge(6), top == 1
  end
  return 2, 2, true
end

---@return floating-note.Editor
local function editor()
  local tabs = #vim.api.nvim_list_tabpages()
  local stal = vim.o.showtabline
  local top = (stal == 2 or (stal == 1 and tabs > 1)) and 1 or 0

  local ls = vim.o.laststatus
  local status = 0
  if ls == 2 or ls == 3 then
    status = 1
  elseif ls == 1 then
    local normal = 0
    for _, w in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
      if vim.api.nvim_win_get_config(w).relative == "" then
        normal = normal + 1
      end
    end
    status = normal > 1 and 1 or 0
  end
  return { columns = vim.o.columns, lines = vim.o.lines, top = top, bottom = vim.o.cmdheight + status }
end

---@param window floating-note.WindowOpts
---@param title string
---@return vim.api.keyset.win_config
local function win_config(window, title)
  local bx, by, has_top = border_cells(window.border)
  local g = layout.compute(window, editor(), { x = bx, y = by })
  local cfg = {
    relative = "editor",
    width = g.width,
    height = g.height,
    row = g.row,
    col = g.col,
    border = window.border or "none",
  }
  if has_top then
    cfg.title = " " .. title .. " "
    cfg.title_pos = window.title_pos or "center"
  else
    -- Clears a title left over from a note that had a top border.
    cfg.title = ""
  end
  return cfg
end

---Set window-local options on the float only. `scope = "local"` is
---`:setlocal`, so the global values other windows inherit are untouched.
---@param win integer
---@param wo table<string, any>|nil
local function apply_wo(win, wo)
  for name, value in pairs(wo or {}) do
    local ok, err = pcall(vim.api.nvim_set_option_value, name, value, { scope = "local", win = win })
    if not ok then
      vim.notify(
        string.format("floating-note: cannot set window option %s: %s", name, err),
        vim.log.levels.ERROR
      )
    end
  end
end

---The options `style = "minimal"` sets, so they can be set again after a
---buffer swap (Neovim restores the buffer's own window options on a swap).
local MINIMAL = {
  number = false,
  relativenumber = false,
  cursorline = false,
  cursorcolumn = false,
  foldcolumn = "0",
  spell = false,
  list = false,
  signcolumn = "no",
  colorcolumn = "",
  statuscolumn = "",
  winhighlight = "EndOfBuffer:",
}

---@param win integer
---@param window floating-note.WindowOpts
local function apply_appearance(win, window)
  if window.style == "minimal" then
    apply_wo(win, MINIMAL)
  end
  apply_wo(win, window.wo)
end

---Open the float on `buf`, or move to it, or swap `buf` into it.
---
---| Float state                       | Result                    |
---|-----------------------------------|---------------------------|
---| not open                          | open on `buf`, focus it   |
---| shows `buf`, focused              | close it                  |
---| shows `buf`, focus elsewhere      | focus it                  |
---| shows another buffer              | swap `buf` in, focus it   |
---@param buf integer
---@param window floating-note.WindowOpts Effective window options
---@param title string
---@return "opened"|"closed"|"focused"|"swapped"
function M.toggle(buf, window, title)
  local win = M.win()
  if win and vim.api.nvim_win_get_tabpage(win) ~= vim.api.nvim_get_current_tabpage() then
    -- A float belongs to one tab page; reopen it in the current one.
    M.close()
    win = nil
  end

  state.window, state.title = window, title
  state.bufs[buf] = true

  if not win then
    local cfg = win_config(window, title)
    if window.style then
      cfg.style = window.style
    end
    state.win = vim.api.nvim_open_win(buf, true, cfg)
    apply_wo(state.win, window.wo)
    return "opened"
  end

  local shown = vim.api.nvim_win_get_buf(win)
  if shown == buf then
    if vim.api.nvim_get_current_win() == win then
      M.close()
      return "closed"
    end
    vim.api.nvim_set_current_win(win)
    return "focused"
  end

  if M.on_swap_out then
    M.on_swap_out(shown)
  end
  vim.api.nvim_win_set_buf(win, buf)
  vim.api.nvim_win_set_config(win, win_config(window, title))
  apply_appearance(win, window)
  vim.api.nvim_set_current_win(win)
  return "swapped"
end

---Resize and recentre the float for the current editor size.
function M.resize()
  local win = M.win()
  if win and state.window then
    vim.api.nvim_win_set_config(win, win_config(state.window, state.title or ""))
  end
end

---Close the float. A no-op when it is not open.
function M.close()
  local win = M.win()
  if win then
    pcall(vim.api.nvim_win_close, win, false)
  end
  state.win = nil
end

return M
