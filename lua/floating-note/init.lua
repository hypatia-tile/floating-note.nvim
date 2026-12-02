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
end

return M
