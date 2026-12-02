local config = require("floating-note.config")
local buffer = require("floating-note.buffer")
local float = require("floating-note.float")

local M = {}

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

---Validate and store the configuration, replacing any earlier one.
---Invalid input is reported with `vim.notify` and leaves the previous
---configuration in place.
---@param opts? floating-note.Opts
function M.setup(opts)
  local ok, err = pcall(config.set, opts)
  if not ok then
    notify_error(tostring(err))
    return
  end
  create_autocmds()
end

return M
