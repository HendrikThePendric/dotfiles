local git = require("util.git")

local M = {}
local state
local applied = {}
local retries = {}

local function in_root(bufnr)
  if not state then
    return false
  end
  local name = vim.api.nvim_buf_get_name(bufnr)
  if name == "" then
    return false
  end
  return name == state.root or name:sub(1, #state.root + 1) == state.root .. "/"
end

local function change_base(bufnr, base)
  local ok, gs = pcall(require, "gitsigns")
  if not ok then
    return
  end
  vim.api.nvim_buf_call(bufnr, function()
    gs.change_base(base, false)
  end)
end

local function apply(bufnr)
  if not state or not in_root(bufnr) then
    return
  end
  if not vim.api.nvim_buf_is_loaded(bufnr) or vim.bo[bufnr].buftype ~= "" then
    return
  end
  if applied[bufnr] then
    return
  end

  local ok, cache = pcall(require, "gitsigns.cache")
  if ok and not cache.cache[bufnr] then
    local n = (retries[bufnr] or 0) + 1
    retries[bufnr] = n
    if n <= 3 then
      vim.defer_fn(function()
        if state and vim.api.nvim_buf_is_valid(bufnr) then
          apply(bufnr)
        end
      end, 100)
    end
    return
  end

  retries[bufnr] = nil
  change_base(bufnr, state.base)
  applied[bufnr] = true
end

local function clear_buf(bufnr)
  if not applied[bufnr] then
    return
  end
  if vim.api.nvim_buf_is_valid(bufnr) then
    change_base(bufnr, nil)
  end
  applied[bufnr] = nil
end

function M.set(ref, root)
  root = root or git.repo_root(0)
  if not root then
    vim.notify("Review base: not in a git repository", vim.log.levels.ERROR)
    return
  end

  local base = git.merge_base(ref, root)
  if not base then
    vim.notify("Review base: could not compute merge-base for " .. ref, vim.log.levels.ERROR)
    return
  end

  if state and state.root ~= root then
    for bufnr in pairs(applied) do
      clear_buf(bufnr)
    end
  end

  applied = {}
  retries = {}
  state = { root = root, ref = ref, base = base }

  for _, bufnr in ipairs(vim.api.nvim_list_bufs()) do
    apply(bufnr)
  end

  vim.notify(("Review base: %s (merge-base %s)"):format(ref, base:sub(1, 8)), vim.log.levels.INFO)
end

function M.clear()
  if not state then
    vim.notify("Review base: not active", vim.log.levels.INFO)
    return
  end
  for bufnr in pairs(applied) do
    clear_buf(bufnr)
  end
  applied = {}
  retries = {}
  state = nil
  vim.notify("Review base cleared", vim.log.levels.INFO)
end

-- Whether the review base applies where the user is now: the current file's repo, or — when
-- the current buffer is not a file (dashboard, explorer, empty buffer) — the cwd's. Without the
-- cwd fallback, <leader>gd from the dashboard got no base and listed only uncommitted changes.
local function active_here()
  if not state then
    return false
  end
  local bufnr = vim.api.nvim_get_current_buf()
  if vim.api.nvim_buf_get_name(bufnr) ~= "" and vim.bo[bufnr].buftype == "" then
    return in_root(bufnr)
  end
  local cwd = vim.fn.getcwd()
  return cwd == state.root or cwd:sub(1, #state.root + 1) == state.root .. "/"
end

function M.base()
  if active_here() then
    return state.base
  end
  return nil
end

function M.status()
  if active_here() then
    return "review:" .. state.ref
  end
  return ""
end

function M.setup()
  local group = vim.api.nvim_create_augroup("ReviewBase", { clear = true })
  vim.api.nvim_create_autocmd({ "BufEnter", "BufWinEnter" }, {
    group = group,
    callback = function(args)
      if not state then
        return
      end
      vim.schedule(function()
        if vim.api.nvim_buf_is_valid(args.buf) then
          apply(args.buf)
        end
      end)
    end,
  })
  vim.api.nvim_create_autocmd("BufWipeout", {
    group = group,
    callback = function(args)
      applied[args.buf] = nil
      retries[args.buf] = nil
    end,
  })
end

return M
