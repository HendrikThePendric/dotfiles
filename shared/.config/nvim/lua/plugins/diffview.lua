local base_candidates = { "origin/master", "origin/main" }

local function base_ref()
  for _, ref in ipairs(base_candidates) do
    vim.fn.systemlist({ "git", "rev-parse", "--verify", "--quiet", ref })
    if vim.v.shell_error == 0 then
      return ref
    end
  end

  local out = vim.fn.systemlist({ "git", "symbolic-ref", "--short", "refs/remotes/origin/HEAD" })
  if vim.v.shell_error == 0 and out[1] and out[1] ~= "" then
    return out[1]
  end
end

local function open_rev(rev)
  if not rev then
    vim.notify("Diffview: could not determine a base branch", vim.log.levels.WARN)
    return
  end
  vim.cmd("DiffviewOpen " .. vim.fn.fnameescape(rev))
end

local function review_branch()
  local base = base_ref()
  open_rev(base and (base .. "...HEAD"))
end

local function review_commits()
  local base = base_ref()
  if not base then
    vim.notify("Diffview: could not determine a base branch", vim.log.levels.WARN)
    return
  end
  vim.cmd("DiffviewFileHistory --range=" .. vim.fn.fnameescape(base .. "..HEAD"))
end

return {
  "sindrets/diffview.nvim",
  cmd = {
    "DiffviewOpen",
    "DiffviewClose",
    "DiffviewFileHistory",
    "DiffviewToggleFiles",
    "DiffviewFocusFiles",
    "DiffviewRefresh",
  },
  keys = {
    { "<leader>gv", review_branch, desc = "Diff vs Remote Master/Main" },
    { "<leader>gw", "<cmd>DiffviewOpen<cr>", desc = "Diff Working Tree" },
    { "<leader>gL", review_commits, desc = "Branch Commits (File History)" },
    { "<leader>gH", "<cmd>DiffviewFileHistory %<cr>", desc = "File History (Current File)" },
    { "<leader>gC", "<cmd>DiffviewClose<cr>", desc = "Close Diffview" },
  },
  opts = {
    enhanced_diff_hl = true,
    use_icons = true,
    view = {
      default = { layout = "diff2_horizontal", winbar_info = true },
      file_history = { layout = "diff2_horizontal", winbar_info = true },
      merge_tool = { layout = "diff3_horizontal", winbar_info = true },
    },
    file_panel = {
      listing_style = "tree",
      tree_options = { flatten_dirs = true, folder_statuses = "always" },
      win_config = { position = "left", width = 40 },
    },
    file_history_panel = {
      win_config = { position = "bottom", height = 16 },
    },
    hooks = {
      diff_buf_read = function()
        vim.opt_local.wrap = false
        vim.opt_local.list = false
        vim.opt_local.number = true
        vim.opt_local.relativenumber = false
        vim.opt_local.cursorline = true
      end,
    },
  },
}
