local M = {}

---A fresh directory with symlinks resolved, removed by `cleanup`.
function M.tempdir()
  local dir = vim.fn.tempname()
  vim.fn.mkdir(dir, "p")
  return vim.fn.resolve(dir)
end

function M.read(path)
  local f = io.open(path, "r")
  if not f then
    return nil
  end
  local s = f:read("*a")
  f:close()
  return s
end

function M.write(path, s)
  local f = assert(io.open(path, "w"))
  f:write(s)
  f:close()
end

---Replace vim.notify and collect its messages.
function M.capture_notify()
  local messages = {}
  local original = vim.notify
  vim.notify = function(msg, level)
    table.insert(messages, { msg = msg, level = level })
  end
  return messages, function()
    vim.notify = original
  end
end

---Floating windows in the current tab page.
function M.floats()
  local out = {}
  for _, w in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
    if vim.api.nvim_win_get_config(w).relative ~= "" then
      table.insert(out, w)
    end
  end
  return out
end

---Reset editor state between specs.
function M.reset(dir)
  require("floating-note").close()
  require("floating-note.config").reset()
  pcall(vim.cmd, "silent! only!")
  for _, w in ipairs(vim.api.nvim_list_wins()) do
    if vim.api.nvim_win_get_config(w).relative ~= "" then
      pcall(vim.api.nvim_win_close, w, true)
    end
  end
  pcall(vim.cmd, "silent! tabonly!")
  vim.cmd("silent! %bwipeout!")
  if dir then
    vim.fn.system({ "chmod", "-R", "u+w", dir })
    vim.fn.delete(dir, "rf")
  end
end

return M
