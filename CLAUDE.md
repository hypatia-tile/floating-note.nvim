# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Overview

floating-note.nvim is a Neovim plugin (0.10 or later) for named notes shown
in one floating window. Each note is a real file buffer; the user defines
notes in `setup({ notes = ... })`. `README.md` is the user-facing reference
for options and behaviour; `docs/roadmap.md` holds the design decisions.

## Modules

All modules live flat under `lua/floating-note/`. Only `config` and `float`
hold state.

- **init.lua** — public surface: `setup(opts)`, `toggle(name)`, `close()`,
  `presets`. `setup()` validates through `config`, then recreates the
  keymaps, the `:FloatingNote` command and the `floating-note` augroup
  (`VimResized`, and the autosave handlers when `autosave` is on).
- **config.lua** — state: the validated configuration. Validation errors
  name the offending note; `set()` keeps the previous configuration on bad
  input. `window(name)` merges built-in defaults, top-level `window` and the
  note's `window` (`wo` key by key, lists replaced). `resolve_path(name)`
  evaluates a function path, expands `~` and makes the path absolute.
- **buffer.lua** — `get(path)` returns the file buffer for an exact path
  (symlinks in the directory resolved first, as Neovim does for buffer
  names); `save(buf)` writes only modified buffers, creates parent
  directories, and reports failures with `vim.notify`.
- **float.lua** — state: the plugin's single float, tracked by window id,
  and the buffers it has shown. `toggle(buf, window, title)` implements the
  toggle table in `README.md`. Window options are set with
  `scope = "local"` so they do not leak.
- **layout.lua** — `compute(size, editor, border)`, a pure function with no
  `vim.api` calls.
- **presets.lua** — `presets.diary`; the only code that reads
  `NVIM_FLOATING_MEMO_DIR` or the date.

## Design decisions that hold

- No defaults: a bare `setup()` defines no notes and no keymaps.
- One shared float; toggling another note swaps the buffer in place. The
  plugin never adopts a float it did not create.
- Notes are always file buffers; there is no scratch fallback.
- No `plugin/` directory and no keymaps inside the float.

## Testing

```sh
make test
```

Runs the plenary busted specs in `tests/` in headless Neovim. XDG
directories point under `.tests/`, so the user's configuration is not
loaded. `tests/helpers.lua` has shared helpers (temp directories, capturing
`vim.notify`, resetting editor state between specs). CI runs the same
command on Neovim 0.10 and nightly.
