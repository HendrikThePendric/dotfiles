return {
  "nvim-lualine/lualine.nvim",
  dependencies = { "nvim-tree/nvim-web-devicons" },
  opts = function(_, opts)
    opts.options.globalstatus = false

    -- Custom component for multicursor status
    local function multicursor_status()
      local ok, mc = pcall(require, "multicursor-nvim")
      if ok and mc.hasCursors() then
        return "󰘎"
      end
      return ""
    end

    -- Git branch only in sandboxes. On the host the branch shows in the tmux
    -- status bar instead, so we keep lualine lean; in a sandbox each tmux window
    -- is a different branch, so the branch belongs in nvim here.
    opts.sections.lualine_b = {
      {
        "branch",
        cond = function()
          return require("util.agent").is_sandbox()
        end,
        separator = { right = "" },
      },
      {
        multicursor_status,
        color = { bg = "#fab387", fg = "#11111b" },
        separator = { right = "" },
      },
    }
    local function review_base()
      local ok, review = pcall(require, "util.review")
      return ok and review.status() or ""
    end

    -- Clock in lualine z is not needed so we move y to z and x to y
    opts.sections.lualine_z = opts.sections.lualine_y
    opts.sections.lualine_y = opts.sections.lualine_x
    opts.sections.lualine_x = {
      {
        review_base,
        cond = function()
          return review_base() ~= ""
        end,
        color = { fg = "#fab387" },
      },
    }
    return opts
  end,
}
