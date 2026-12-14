if vim.g.loaded_gitutils then return end
vim.g.loaded_gitutils = true

local subcmds = {
  "checkout",
  "commit",
  "amend",
  "extend",
  "diffthis",
  "diff",
  "diffpast",
  "rebase",
  "continue",
}

vim.api.nvim_create_user_command("Gitutils", function(opts)
  local sub = opts.args
  if not vim.tbl_contains(subcmds, sub) then
    vim.notify("Gitutils: unknown subcommand: " .. sub, vim.log.levels.ERROR)
    return
  end
  require("gitutils")[sub]()
end, {
  nargs = 1,
  complete = function()
    return subcmds
  end,
})
