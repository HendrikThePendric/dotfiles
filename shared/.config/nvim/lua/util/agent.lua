-- Single source of truth for "which agent, and are we in a sandbox".
--
-- Sandboxes declare their agent via the AIS_AGENT image ENV (claude|opencode).
-- Regular hosts have no AIS_AGENT: Claude Code on macOS, OpenCode on Linux.

local M = {}

-- Keyed on AIS_AGENT, which the ai-sandbox image sets, rather than on IS_SANDBOX:
-- sbx no longer exports IS_SANDBOX (seen on v0.54), which silently turned off every
-- sandbox branch in this config — clipboard included.
function M.is_sandbox()
  return vim.env.AIS_AGENT ~= nil
end

function M.name()
  if vim.env.AIS_AGENT then
    return vim.env.AIS_AGENT
  end
  return vim.loop.os_uname().sysname == "Darwin" and "claude" or "opencode"
end

return M
