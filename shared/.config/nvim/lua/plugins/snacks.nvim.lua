return {
  "folke/snacks.nvim",
  init = function()
    require("util.review").setup()
  end,
  keys = {
    {
      "<leader>gR",
      function()
        local git = require("util.git")
        local review = require("util.review")
        local cwd = git.repo_root(0)
        if not cwd then
          vim.notify("Review base: not in a git repository", vim.log.levels.ERROR)
          return
        end
        git.fetch_origin(cwd, function()
          git.pick_remote("Review base:", { cwd = cwd, clear = review.status() ~= "" }, function(choice)
            if choice == "Clear review base" then
              review.clear()
            else
              review.set(choice, cwd)
            end
          end)
        end)
      end,
      desc = "Review Base",
    },
    {
      "<leader>gd",
      function()
        local base = require("util.review").base()
        local opts = base and { base = base } or {}
        require("snacks").picker.git_diff(opts)
      end,
      desc = "Git Diff (hunks)",
    },
    {
      -- Overrides LazyVim's "Git Diff (origin)": the same grouped view, one entry per file,
      -- but against the review base when one is set. <leader>gd walks the same diff by hunk.
      "<leader>gD",
      function()
        local base = require("util.review").base()
        require("snacks").picker.git_diff({ base = base or "origin", group = true })
      end,
      desc = "Git Diff (files)",
    },
  },
  opts = {
    indent = {
      animate = {
        enabled = false,
      },
    },
    dashboard = {
      enabled = false,
    },
    lazygit = {
      enabled = false,
    },
    terminal = {
      enabled = false,
    },
    explorer = {
      enabled = false,
    },
    picker = {
      enabled = true,
      layout = {
        preset = "default",
        layout = {
          box = "horizontal",
          width = 0.95,
          height = 0.95,
          {
            box = "vertical",
            border = true,
            title = "{title} {live} {flags}",
            width = 0.3,
            min_width = 25,
            max_width = 55,
            { win = "input", height = 1, border = "bottom" },
            { win = "list", border = "none" },
          },
          { win = "preview", title = "{preview}", border = true },
        },
      },
      sources = {
        projects = {
          enabled = false,
          -- Project roots differ per host: ~/Apps on macOS, ~/projects on Linux.
          dev = { "~/Apps", "~/projects" },
          patterns = { ".git", "_darcs", ".hg", ".bzr", ".svn", "package.json", "Makefile", "pyproject.toml" },
          recent = false,
        },
      },
    },
  },
}
