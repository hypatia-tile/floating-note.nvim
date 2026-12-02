# floating-note.nvim

Named notes in a floating window for Neovim. Each note is a real file;
toggle it with a key or `:FloatingNote`, and it is saved when you leave.

Requires Neovim 0.10 or later.

## Installation

With [lazy.nvim](https://github.com/folke/lazy.nvim):

```lua
{
  "hypatia-tile/floating-note.nvim",
  config = function()
    local fn = require("floating-note")
    fn.setup({
      notes = {
        diary = vim.tbl_extend("force", fn.presets.diary, { key = "<Leader>od" }),
        todo = {
          path = "~/notes/todo.md",
          title = "Todo",
          key = "<Leader>ot",
          window = { width = 60, height = 0.5 },
        },
      },
    })
  end,
}
```

A bare `setup()` defines no notes and no mappings.

## Usage

- `require("floating-note").toggle(name)` toggles the note `name`.
- `require("floating-note").close()` closes the float; it does nothing when
  none is open.
- `:FloatingNote {name}` toggles a note, with completion. `:FloatingNote`
  without an argument lets you pick one with `vim.ui.select`.

The plugin owns a single floating window:

| Situation when a note is toggled | Result |
|---|---|
| No float open | Open the float with that note and focus it |
| Float shows this note and is focused | Close it |
| Float shows this note, focus is elsewhere | Focus it |
| Float shows a different note | Swap the buffer in place; update title and size |

A note whose `path` is a function is resolved again on every toggle, so the
diary moves to the new day after midnight and is swapped in like a different
note.

## Options

```lua
require("floating-note").setup({
  -- Write modified notes when the float closes, swaps to another note,
  -- loses focus, and when Neovim exits. Default: true.
  autosave = true,

  -- Window options for every note. Each note's own `window` merges over these.
  window = {
    width = 0.8,          -- 0 < x < 1: ratio of the editor; x >= 1: columns
    height = 0.8,         -- 0 < x < 1: ratio of the editor; x >= 1: lines
    border = "rounded",   -- any `border` accepted by nvim_open_win()
    title_pos = "center", -- "left", "center" or "right"
    style = "minimal",    -- "minimal" or false
    wo = { wrap = true, linebreak = true }, -- window-local options, merged key by key
  },

  notes = {
    -- <name> = { ... }
    example = {
      path = "~/notes/example.md", -- string, or function returning a string (required)
      title = "Example",           -- default: the note's name
      key = "<Leader>oe",          -- normal-mode mapping to toggle it (optional)
      window = {},                 -- overrides of the top-level window options
    },
  },
})
```

- `path` has `~` expanded and is made absolute. Missing parent directories
  are created on the first write. A path that cannot be written is reported
  with an error notification.
- The float is always centred, stays inside the editor (border included),
  and follows `VimResized`.
- `wo` is set only on the float; it does not leak into other windows.
- Invalid options are reported when `setup()` runs, naming the note, and
  the previous configuration stays in place.
- Calling `setup()` again replaces the whole configuration, including the
  mappings created by the previous call.

## Presets

`require("floating-note").presets.diary` is one note per day at
`$NVIM_FLOATING_MEMO_DIR/diary/YYYY-MM-DD.md`. When `NVIM_FLOATING_MEMO_DIR`
is unset or empty, it uses `stdpath("data")/floating-note/diary/` instead.
Add a key or other fields with `vim.tbl_extend`, as in the example above.

## Development

```sh
make test
```

runs the [plenary.nvim](https://github.com/nvim-lua/plenary.nvim) busted
specs under `tests/` in headless Neovim. plenary is cloned into `.tests/` on
the first run, and your own Neovim configuration is not loaded.
