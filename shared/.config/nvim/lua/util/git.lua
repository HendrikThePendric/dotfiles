local M = {}

local function cmd(cwd, args)
  local ret = { "git" }
  if cwd then
    vim.list_extend(ret, { "-C", cwd })
  end
  vim.list_extend(ret, args)
  return ret
end

function M.remotes(cwd)
  local out = vim.fn.systemlist(cmd(cwd, { "remote" }))
  if vim.v.shell_error ~= 0 then
    return {}
  end
  return out
end

function M.remote_branches(cwd)
  local out = vim.fn.systemlist(cmd(cwd, {
    "for-each-ref",
    "--sort=-committerdate",
    "--format=%(refname)",
    "refs/remotes",
  }))
  if vim.v.shell_error ~= 0 then
    return {}
  end

  local seen, list = {}, {}
  for _, ref in ipairs(out) do
    local name = ref:match("^refs/remotes/(.+)$")
    if name and not name:match("/HEAD$") and not seen[name] then
      seen[name] = true
      table.insert(list, name)
    end
  end
  return list
end

local function exists(ref, cwd)
  vim.fn.systemlist(cmd(cwd, { "rev-parse", "--verify", "--quiet", ref }))
  return vim.v.shell_error == 0
end

function M.default_remote_branch(cwd)
  local remotes = M.remotes(cwd)
  if #remotes == 0 then
    return nil
  end

  table.sort(remotes, function(a, b)
    if a == b then
      return false
    end
    if a == "origin" then
      return true
    end
    if b == "origin" then
      return false
    end
    return a < b
  end)

  for _, remote in ipairs(remotes) do
    local ref = remote .. "/HEAD"
    local out = vim.fn.systemlist(cmd(cwd, { "symbolic-ref", "--short", "refs/remotes/" .. ref }))
    if vim.v.shell_error == 0 and out[1] and out[1] ~= "" and exists(out[1], cwd) then
      return out[1]
    end
  end

  for _, remote in ipairs(remotes) do
    for _, branch in ipairs({ "master", "main" }) do
      local ref = remote .. "/" .. branch
      if exists(ref, cwd) then
        return ref
      end
    end
  end
end

function M.merge_base(ref, cwd)
  local out = vim.fn.systemlist(cmd(cwd, { "merge-base", ref, "HEAD" }))
  if vim.v.shell_error ~= 0 or not out[1] or out[1] == "" then
    return nil
  end
  return out[1]
end

function M.repo_root(bufnr)
  local cwd = vim.fn.getcwd()
  if bufnr and vim.api.nvim_buf_is_valid(bufnr) then
    local name = vim.api.nvim_buf_get_name(bufnr)
    if name ~= "" and vim.bo[bufnr].buftype == "" then
      cwd = vim.fn.fnamemodify(name, ":h")
    end
  end

  local out = vim.fn.systemlist(cmd(cwd, { "rev-parse", "--show-toplevel" }))
  if vim.v.shell_error ~= 0 or not out[1] then
    return nil
  end
  return out[1]
end

function M.fetch_origin(cwd, cb)
  cwd = cwd or M.repo_root(0)

  local has_origin = false
  for _, remote in ipairs(M.remotes(cwd)) do
    if remote == "origin" then
      has_origin = true
      break
    end
  end
  if not has_origin then
    cb(false)
    return
  end

  vim.notify("Fetching origin…", vim.log.levels.INFO)

  local done = false
  local function finish(ok, err)
    if done then
      return
    end
    done = true
    -- vim.system's exit callback runs in a fast event context, where vim.fn.* and
    -- vim.ui.select are not allowed (E5560). Hand the result back to the main loop.
    vim.schedule(function()
      if not ok then
        vim.notify(
          "git fetch origin failed: " .. (err or "unknown error") .. "; using cached refs",
          vim.log.levels.WARN
        )
      end
      cb(ok)
    end)
  end

  local ok, proc = pcall(vim.system, cmd(cwd, { "fetch", "--quiet", "--prune", "origin" }), {
    text = true,
    env = { GIT_TERMINAL_PROMPT = "0" },
  }, function(obj)
    finish(obj.code == 0, obj.code ~= 0 and vim.trim(obj.stderr or "") or nil)
  end)

  if not ok then
    finish(false, "could not start git fetch")
    return
  end

  vim.defer_fn(function()
    if not done then
      pcall(function()
        proc:kill("sigterm")
      end)
      finish(false, "timed out")
    end
  end, 10000)
end

function M.pick_remote(prompt, opts, cb)
  opts = opts or {}
  local cwd = opts.cwd or M.repo_root(0)
  local list = M.remote_branches(cwd)
  if #list == 0 then
    vim.notify("No remote branches found. Is this a git repo with a remote?", vim.log.levels.WARN)
    return
  end

  local default = M.default_remote_branch(cwd)
  local seen, items = {}, {}
  if default then
    table.insert(items, default)
    seen[default] = true
  end
  if opts.clear then
    table.insert(items, "Clear review base")
  end
  for _, name in ipairs(list) do
    if not seen[name] then
      seen[name] = true
      table.insert(items, name)
    end
  end

  vim.ui.select(items, {
    prompt = prompt,
    format_item = function(name)
      if name == "Clear review base" then
        return name
      end
      if name == default then
        return name .. " (default)"
      end
      return name
    end,
  }, function(choice)
    if choice then
      cb(choice)
    end
  end)
end

return M
