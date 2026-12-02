---Ready-made notes for users to opt into. Nothing here is enabled unless
---the user puts it in `setup({ notes = ... })`.
local M = {}

---The directory daily notes go to: `$NVIM_FLOATING_MEMO_DIR/diary`, or
---`stdpath("data")/floating-note/diary` when the variable is unset or empty.
---@return string
function M.diary_dir()
  local base = vim.env.NVIM_FLOATING_MEMO_DIR
  if base == nil or base == "" then
    return vim.fs.joinpath(vim.fn.stdpath("data"), "floating-note", "diary")
  end
  return vim.fs.joinpath(base, "diary")
end

---Today's diary file, `<diary_dir>/YYYY-MM-DD.md`. Evaluated on every
---toggle, so the note moves to the new day after midnight.
---@return string
function M.diary_path()
  return vim.fs.joinpath(M.diary_dir(), os.date("%Y-%m-%d") .. ".md")
end

---One note per day. Add a key with
---`vim.tbl_extend("force", presets.diary, { key = "<Leader>od" })`.
---@type floating-note.NoteOpts
M.diary = {
  path = M.diary_path,
}

return M
