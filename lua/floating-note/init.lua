local config = require("floating-note.config")
local buffer = require("floating-note.buffer")
local float = require("floating-note.float")

local M = {}

M.presets = require("floating-note.presets")

local KEYMAP_DESC = "floating-note: toggle "

local function notify_error(msg)
  vim.notify(msg, vim.log.levels.ERROR)
end

---Toggle the note `name` in the plugin's float.
---@param name string
function M.toggle(name)
  if not config.note(name) then
    local names = config.names()
    local defined = #names > 0 and table.concat(names, ", ") or "none"
    notify_error(string.format("floating-note: unknown note %q (defined: %s)", tostring(name), defined))
    return
  end
  local path, err = config.resolve_path(name)
  if not path then
    notify_error(err)
    return
  end
  float.toggle(buffer.get(path), config.window(name), config.title(name))
end

---Close the float. A no-op when it is not open.
function M.close()
  float.close()
end

---@type integer|nil
local augroup = nil

---Save every note buffer the float has shown.
local function save_all()
  for _, buf in ipairs(float.shown_bufs()) do
    buffer.save(buf)
  end
end

---(Re)create the plugin's autocmds. All of them live in one augroup that
---is cleared first, so repeated setup() calls leave no stale handlers.
local function create_autocmds()
  augroup = vim.api.nvim_create_augroup("floating-note", { clear = true })
  float.on_swap_out = nil

  vim.api.nvim_create_autocmd("VimResized", {
    group = augroup,
    desc = "floating-note: resize the float",
    callback = function()
      float.resize()
    end,
  })

  if not config.autosave() then
    return
  end

  float.on_swap_out = buffer.save

  vim.api.nvim_create_autocmd("WinLeave", {
    group = augroup,
    desc = "floating-note: save the note when focus leaves the float",
    callback = function()
      local win = float.win()
      if win and vim.api.nvim_get_current_win() == win then
        buffer.save(vim.api.nvim_win_get_buf(win))
      end
    end,
  })

  vim.api.nvim_create_autocmd("WinClosed", {
    group = augroup,
    desc = "floating-note: save the note when the float closes",
    callback = function(args)
      local win = float.win()
      if win and tonumber(args.match) == win then
        buffer.save(vim.api.nvim_win_get_buf(win))
      end
    end,
  })

  -- QuitPre runs before Neovim refuses to quit over modified buffers, so
  -- :qa succeeds; VimLeavePre covers every other way of exiting.
  vim.api.nvim_create_autocmd({ "QuitPre", "VimLeavePre" }, {
    group = augroup,
    desc = "floating-note: save notes when Neovim exits",
    callback = save_all,
  })
end

---Remove mappings an earlier setup() created. A key the user has since
---mapped to something else is left alone.
---@param keys (string|nil)[]
local function remove_keymaps(keys)
  for _, key in pairs(keys) do
    local map = vim.fn.maparg(key, "n", false, true)
    if type(map.desc) == "string" and vim.startswith(map.desc, KEYMAP_DESC) then
      pcall(vim.keymap.del, "n", key)
    end
  end
end

local function create_keymaps()
  for _, name in ipairs(config.names()) do
    local key = config.note(name).key
    if key then
      vim.keymap.set("n", key, function()
        M.toggle(name)
      end, { silent = true, desc = KEYMAP_DESC .. name })
    end
  end
end

local function create_command()
  vim.api.nvim_create_user_command("FloatingNote", function(args)
    if args.args ~= "" then
      M.toggle(args.args)
      return
    end
    local names = config.names()
    if #names == 0 then
      notify_error("floating-note: no notes are defined")
      return
    end
    vim.ui.select(names, { prompt = "Floating note" }, function(choice)
      if choice then
        M.toggle(choice)
      end
    end)
  end, {
    nargs = "?",
    desc = "Toggle a floating note",
    complete = function(lead)
      return vim.tbl_filter(function(name)
        return vim.startswith(name, lead)
      end, config.names())
    end,
  })
end

---Validate and store the configuration, replacing any earlier one.
---Invalid input is reported with `vim.notify` and leaves the previous
---configuration in place.
---@param opts? floating-note.Opts
function M.setup(opts)
  local previous = {}
  for _, name in ipairs(config.names()) do
    table.insert(previous, config.note(name).key)
  end

  local ok, err = pcall(config.set, opts)
  if not ok then
    notify_error(tostring(err))
    return
  end

  remove_keymaps(previous)
  create_keymaps()
  create_command()
  create_autocmds()
end

return M
