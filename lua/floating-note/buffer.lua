---Note buffers: always real file buffers, looked up by exact absolute path.
local M = {}

---The name Neovim gives a buffer for `path`: symlinks in the directory
---part are resolved (on macOS `/var` is `/private/var`, for example).
---@param path string Absolute path
---@return string
function M.canonical(path)
  local dir, base = vim.fs.dirname(path), vim.fs.basename(path)
  local real = (vim.uv or vim.loop).fs_realpath(dir)
  if not real then
    return path
  end
  return vim.fs.joinpath(real, base)
end

---Find a buffer whose name is exactly `path`.
---@param path string Absolute path
---@return integer|nil
local function find(path)
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_valid(buf) and vim.api.nvim_buf_get_name(buf) == path then
      return buf
    end
  end
end

---Get the buffer for `path`, creating and loading it if needed.
---The file does not have to exist yet.
---@param path string Absolute path
---@return integer buf
function M.get(path)
  path = M.canonical(path)
  local buf = find(path) or vim.fn.bufadd(path)
  -- Options first: 'swapfile' has to be off before the buffer is loaded,
  -- or loading it creates a swap file.
  vim.bo[buf].swapfile = false
  if not vim.api.nvim_buf_is_loaded(buf) then
    vim.fn.bufload(buf)
  end
  vim.bo[buf].buflisted = true
  vim.bo[buf].bufhidden = "hide"
  vim.bo[buf].swapfile = false
  if vim.bo[buf].filetype == "" then
    local ft = vim.filetype.match({ buf = buf, filename = path })
    if ft then
      vim.bo[buf].filetype = ft
    end
  end
  return buf
end

---Write `buf` if it is modified, creating missing parent directories.
---Failures are reported with `vim.notify` at error level.
---@param buf integer
---@return boolean ok True when the buffer is saved or did not need saving
function M.save(buf)
  if not vim.api.nvim_buf_is_valid(buf) or not vim.bo[buf].modified then
    return true
  end
  local path = vim.api.nvim_buf_get_name(buf)
  local dir = vim.fs.dirname(path)
  if vim.fn.isdirectory(dir) == 0 then
    local ok, made = pcall(vim.fn.mkdir, dir, "p")
    if not ok or made == 0 then
      vim.notify(
        string.format("floating-note: cannot create directory %s", dir),
        vim.log.levels.ERROR
      )
      return false
    end
  end
  local ok, err = pcall(vim.api.nvim_buf_call, buf, function()
    vim.cmd("silent keepalt lockmarks write")
  end)
  if not ok then
    vim.notify(
      string.format("floating-note: cannot write %s: %s", path, err),
      vim.log.levels.ERROR
    )
    return false
  end
  return true
end

return M
