local config = require("floating-note.config")

describe("config", function()
  after_each(function()
    config.reset()
  end)

  describe("validation", function()
    local function err_of(opts)
      local ok, err = pcall(config.set, opts)
      assert.is_false(ok)
      return err
    end

    it("accepts no arguments and defines no notes", function()
      config.set()
      assert.are.same({}, config.names())
    end)

    it("rejects a non-table opts", function()
      assert.matches("expects a table", err_of("nope"))
    end)

    it("rejects a non-table `notes`", function()
      assert.matches("`notes` must be a table", err_of({ notes = "x" }))
    end)

    it("rejects a path that is neither string nor function, naming the note", function()
      local err = err_of({ notes = { todo = { path = 42 } } })
      assert.matches('"todo"', err)
      assert.matches("`path` must be a string or a function", err)
    end)

    it("rejects a missing path", function()
      assert.matches('"todo"', err_of({ notes = { todo = {} } }))
    end)

    it("rejects a key of an unknown type, naming the note", function()
      local err = err_of({ notes = { todo = { path = "/x", key = 1 } } })
      assert.matches('"todo"', err)
      assert.matches("`key` must be a string", err)
    end)

    it("rejects bad window options, naming the note", function()
      local err = err_of({ notes = { todo = { path = "/x", window = { width = -1 } } } })
      assert.matches('"todo"', err)
      assert.matches("width", err)
    end)

    it("rejects bad top-level window options", function()
      assert.matches("title_pos", err_of({ window = { title_pos = "middle" } }))
    end)

    it("keeps the previous configuration when the new one is invalid", function()
      config.set({ notes = { a = { path = "/a" } } })
      pcall(config.set, { notes = { b = { path = 1 } } })
      assert.are.same({ "a" }, config.names())
    end)
  end)

  describe("replacing", function()
    it("replaces the previous configuration completely", function()
      config.set({ notes = { a = { path = "/a" } }, window = { width = 10 }, autosave = false })
      config.set({ notes = { b = { path = "/b" } } })
      assert.are.same({ "b" }, config.names())
      assert.is_nil(config.note("a"))
      assert.is_true(config.autosave())
      assert.are.equal(config.default_window.width, config.window("b").width)
    end)

    it("does not share tables with the caller", function()
      local opts = { notes = { a = { path = "/a" } } }
      config.set(opts)
      opts.notes.a.path = "/changed"
      assert.are.equal("/a", config.note("a").path)
    end)
  end)

  describe("window merging", function()
    it("uses the built-in defaults when nothing is given", function()
      config.set({ notes = { a = { path = "/a" } } })
      assert.are.same(config.default_window, config.window("a"))
    end)

    it("merges note over top-level over defaults", function()
      config.set({
        window = { width = 0.5, border = "single", wo = { number = true } },
        notes = {
          a = { path = "/a", window = { width = 40, wo = { wrap = false } } },
          b = { path = "/b" },
        },
      })
      local a = config.window("a")
      assert.are.equal(40, a.width)
      assert.are.equal("single", a.border)
      assert.are.equal(0.8, a.height)
      assert.are.same({ wrap = false, linebreak = true, number = true }, a.wo)

      local b = config.window("b")
      assert.are.equal(0.5, b.width)
      assert.are.same({ wrap = true, linebreak = true, number = true }, b.wo)
    end)

    it("replaces list-like borders instead of merging them", function()
      local border = { "+", "-", "+", "|", "+", "-", "+", "|" }
      config.set({
        window = { border = border },
        notes = { a = { path = "/a", window = { border = { "x" } } } },
      })
      assert.are.same({ "x" }, config.window("a").border)
    end)

    it("defaults the title to the note name", function()
      config.set({ notes = { a = { path = "/a" }, b = { path = "/b", title = "Bee" } } })
      assert.are.equal("a", config.title("a"))
      assert.are.equal("Bee", config.title("b"))
    end)
  end)

  describe("path resolution", function()
    it("keeps an absolute string path", function()
      config.set({ notes = { a = { path = "/tmp/a.md" } } })
      assert.are.equal("/tmp/a.md", config.resolve_path("a"))
    end)

    it("expands ~", function()
      config.set({ notes = { a = { path = "~/notes/a.md" } } })
      assert.are.equal(vim.fs.normalize(vim.env.HOME) .. "/notes/a.md", config.resolve_path("a"))
    end)

    it("makes a relative path absolute against the current directory", function()
      config.set({ notes = { a = { path = "notes/a.md" } } })
      assert.are.equal(vim.fs.normalize(vim.fn.getcwd()) .. "/notes/a.md", config.resolve_path("a"))
    end)

    it("calls a function path on every resolution", function()
      local n = 0
      config.set({
        notes = {
          a = {
            path = function()
              n = n + 1
              return "/tmp/a" .. n .. ".md"
            end,
          },
        },
      })
      assert.are.equal("/tmp/a1.md", config.resolve_path("a"))
      assert.are.equal("/tmp/a2.md", config.resolve_path("a"))
    end)

    it("expands ~ in a function's result", function()
      config.set({ notes = { a = { path = function() return "~/a.md" end } } })
      assert.are.equal(vim.fs.normalize(vim.env.HOME) .. "/a.md", config.resolve_path("a"))
    end)

    it("reports a function that returns a non-string", function()
      config.set({ notes = { a = { path = function() return nil end } } })
      local path, err = config.resolve_path("a")
      assert.is_nil(path)
      assert.matches('"a"', err)
    end)

    it("reports a function that throws", function()
      config.set({ notes = { a = { path = function() error("boom") end } } })
      local path, err = config.resolve_path("a")
      assert.is_nil(path)
      assert.matches("boom", err)
    end)

    it("reports an unknown note", function()
      config.set()
      local path, err = config.resolve_path("nope")
      assert.is_nil(path)
      assert.matches("unknown note", err)
    end)
  end)
end)
