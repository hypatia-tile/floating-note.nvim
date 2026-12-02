local M = {}

M.toggle_note = require("floating-note.control.control").toggle_note

local function get_title()
  local memodir = vim.env.NVIM_FLOATING_MEMO_DIR
  local fmtdate = os.date("%Y-%m-%d")
  if not (memodir == nil or memodir == "") then
    local diary_dir = vim.env.NVIM_FLOATING_MEMO_DIR .. "/diary"
    if vim.fn.isdirectory(diary_dir) == 1 then
      return string.format("%s/%s.md", diary_dir, fmtdate)
    end
  end
  return string.format("/tmp/floating-note_%s.md", fmtdate)
end

local config = require("floating-note.config")

---Validate and store the configuration, replacing any earlier one.
---Invalid input is reported with `vim.notify` and leaves the previous
---configuration in place.
---@param opts? floating-note.Opts
M.setup = function(opts)
  local ok, err = pcall(config.set, opts)
  if not ok then
    vim.notify(tostring(err), vim.log.levels.ERROR)
    return
  end
  vim.keymap.set("n", "<leader>o", function()
    local memodir = get_title()
    M.toggle_note(memodir, {
      border = "rounded",
      title = "Floating Note",
    })
  end, { noremap = true, silent = true, desc = "Toggle Floating-note" })
end

return M
