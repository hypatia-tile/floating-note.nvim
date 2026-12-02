---Configuration: validation, storage and the per-note derived values.
---This module and `float` are the only ones that hold state.
local M = {}

---@class floating-note.WindowOpts
---@field width? number Ratio of the editor (0 < x < 1) or absolute columns (x >= 1)
---@field height? number Ratio of the editor (0 < x < 1) or absolute lines (x >= 1)
---@field border? string|table See `:help nvim_open_win()`
---@field title_pos? "left"|"center"|"right"
---@field style? "minimal"|false
---@field wo? table<string, any> Window-local options applied to the float

---@class floating-note.NoteOpts
---@field path string|fun():string
---@field title? string
---@field key? string
---@field window? floating-note.WindowOpts

---@class floating-note.Opts
---@field notes? table<string, floating-note.NoteOpts>
---@field window? floating-note.WindowOpts
---@field autosave? boolean

---@type floating-note.WindowOpts
M.default_window = {
  width = 0.8,
  height = 0.8,
  border = "rounded",
  title_pos = "center",
  style = "minimal",
  wo = { wrap = true, linebreak = true },
}

local function empty_state()
  return { notes = {}, window = {}, autosave = true }
end

local state = empty_state()

local function is_size(x)
  return x == nil or (type(x) == "number" and x > 0)
end

---@param where string
---@param w any
local function validate_window(where, w)
  if w == nil then
    return
  end
  if type(w) ~= "table" then
    error(where .. ": `window` must be a table, got " .. type(w), 0)
  end
  if not is_size(w.width) then
    error(where .. ": `window.width` must be a positive number", 0)
  end
  if not is_size(w.height) then
    error(where .. ": `window.height` must be a positive number", 0)
  end
  if w.border ~= nil and type(w.border) ~= "string" and type(w.border) ~= "table" then
    error(where .. ": `window.border` must be a string or a table", 0)
  end
  if w.title_pos ~= nil and not vim.tbl_contains({ "left", "center", "right" }, w.title_pos) then
    error(where .. ': `window.title_pos` must be "left", "center" or "right"', 0)
  end
  if w.style ~= nil and w.style ~= false and w.style ~= "minimal" then
    error(where .. ': `window.style` must be "minimal" or false', 0)
  end
  if w.wo ~= nil and type(w.wo) ~= "table" then
    error(where .. ": `window.wo` must be a table", 0)
  end
end

---@param name any
---@param note any
local function validate_note(name, note)
  if type(name) ~= "string" or name == "" then
    error("floating-note: note names must be non-empty strings, got " .. vim.inspect(name), 0)
  end
  local where = string.format("floating-note: note %q", name)
  if type(note) ~= "table" then
    error(where .. " must be a table, got " .. type(note), 0)
  end
  if type(note.path) ~= "string" and type(note.path) ~= "function" then
    error(where .. ": `path` must be a string or a function, got " .. type(note.path), 0)
  end
  if note.title ~= nil and type(note.title) ~= "string" then
    error(where .. ": `title` must be a string, got " .. type(note.title), 0)
  end
  if note.key ~= nil and type(note.key) ~= "string" then
    error(where .. ": `key` must be a string, got " .. type(note.key), 0)
  end
  validate_window(where, note.window)
end

---Validate `opts`. Raises an error naming the offending note on bad input.
---@param opts any
function M.validate(opts)
  if opts == nil then
    return
  end
  if type(opts) ~= "table" then
    error("floating-note: setup() expects a table, got " .. type(opts), 0)
  end
  if opts.notes ~= nil and type(opts.notes) ~= "table" then
    error("floating-note: `notes` must be a table, got " .. type(opts.notes), 0)
  end
  if opts.autosave ~= nil and type(opts.autosave) ~= "boolean" then
    error("floating-note: `autosave` must be a boolean, got " .. type(opts.autosave), 0)
  end
  validate_window("floating-note", opts.window)
  for name, note in pairs(opts.notes or {}) do
    validate_note(name, note)
  end
end

---Validate and store `opts`, replacing any previous configuration.
---Raises an error, and keeps the previous configuration, on bad input.
---@param opts? floating-note.Opts
function M.set(opts)
  M.validate(opts)
  opts = vim.deepcopy(opts or {})
  local new = empty_state()
  new.notes = opts.notes or {}
  new.window = opts.window or {}
  if opts.autosave ~= nil then
    new.autosave = opts.autosave
  end
  state = new
end

---Forget the configuration.
function M.reset()
  state = empty_state()
end

---@return string[] names Defined note names, sorted
function M.names()
  local names = vim.tbl_keys(state.notes)
  table.sort(names)
  return names
end

---@param name string
---@return floating-note.NoteOpts|nil
function M.note(name)
  return state.notes[name]
end

---@return boolean
function M.autosave()
  return state.autosave
end

---Merge window options: later layers win, `wo` is merged key by key.
---Lists such as a custom `border` are replaced, never merged.
---@param ... floating-note.WindowOpts|nil
---@return floating-note.WindowOpts
local function merge_window(...)
  local out = { wo = {} }
  for i = 1, select("#", ...) do
    local layer = select(i, ...)
    for k, v in pairs(layer or {}) do
      if k == "wo" then
        out.wo = vim.tbl_extend("force", out.wo, v)
      else
        out[k] = vim.deepcopy(v)
      end
    end
  end
  return out
end

---The effective window options of a note: built-in defaults, then the
---top-level `window`, then the note's own `window`.
---@param name string
---@return floating-note.WindowOpts
function M.window(name)
  local note = state.notes[name] or {}
  return merge_window(M.default_window, state.window, note.window)
end

---@param name string
---@return string
function M.title(name)
  local note = state.notes[name] or {}
  return note.title or name
end

---Turn a path into an absolute, normalised one, expanding `~`.
---@param path string
---@return string
function M.normalize_path(path)
  local expanded = vim.fs.normalize(path)
  local absolute = vim.fn.fnamemodify(expanded, ":p")
  -- `:p` adds a trailing slash for existing directories; a note is a file.
  return (absolute:gsub("(.)/+$", "%1"))
end

---Resolve a note's path. Called on every toggle, so a function path is
---evaluated again each time.
---@param name string
---@return string|nil path Absolute path, or nil on failure
---@return string|nil err
function M.resolve_path(name)
  local note = state.notes[name]
  if not note then
    return nil, string.format("floating-note: unknown note %q", name)
  end
  local path = note.path
  if type(path) == "function" then
    local ok, result = pcall(path)
    if not ok then
      return nil, string.format("floating-note: note %q: `path` function failed: %s", name, result)
    end
    path = result
  end
  if type(path) ~= "string" or path == "" then
    return nil, string.format("floating-note: note %q: `path` must resolve to a non-empty string", name)
  end
  return M.normalize_path(path)
end

return M
