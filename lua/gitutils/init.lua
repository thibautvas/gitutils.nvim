local M = {}

for fn, mod in pairs({
  checkout = "checkout",
  commit   = "commit",
  amend    = "commit",
  extend   = "commit",
  diffthis = "diff",
  diff     = "diff",
  qf_diff  = "diff",
  diffpast = "diff",
  rebase   = "rebase",
  continue = "rebase",
}) do
  M[fn] = function(...)
    return require("gitutils.actions." .. mod)[fn](...)
  end
end

-- no-op for backward compatibility, might expose some config options in the future
M.setup = function() end

return M
