local M = {}

local gh = require("gitutils.helpers")

local function git_show(rev, filepath)
  local lines = vim.fn.systemlist({ "git", "show", rev .. ":" .. filepath })
  return vim.v.shell_error == 0 and lines or {}
end

local function scratch_buf(lines, filetype)
  local buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].filetype = filetype
  vim.bo[buf].bufhidden = "wipe"
  vim.b[buf].gitutils_diff = true
  return buf
end

local function diff_buf(rev, base)
  local bufname = vim.api.nvim_buf_get_name(0)
  if bufname == "" then
    vim.notify("Gitutils: no file in buffer", vim.log.levels.WARN)
    return
  end
  local filepath = vim.fs.relpath(gh.root(), bufname)
  local filetype = vim.bo.filetype
  if base then
    local buf = scratch_buf(git_show(base, filepath), filetype)
    vim.b[buf].gitutils_file = bufname
    vim.api.nvim_win_set_buf(0, buf)
  end
  vim.cmd("diffthis")
  vim.cmd("vsplit")
  vim.api.nvim_win_set_buf(0, scratch_buf(git_show(rev, filepath), filetype))
  vim.cmd("diffthis")
  vim.cmd("wincmd p")
end

local function last_subjects(rev, base)
  local lines = vim.fn.systemlist({
    "git", "log", "--name-only", "--pretty=format:%x01%s", rev .. "..." .. (base or "HEAD"),
  })
  local subjects = {}
  if vim.v.shell_error ~= 0 then return subjects end
  local subject
  for _, line in ipairs(lines) do
    if line:sub(1, 1) == "\1" then
      subject = line:sub(2)
    elseif line ~= "" and not subjects[line] then
      subjects[line] = subject
    end
  end
  return subjects
end

local function collect_files(rev, base)
  local lines = vim.fn.systemlist({ "git", "diff", "--name-status", rev, base })
  if vim.v.shell_error ~= 0 then
    vim.notify("Gitutils: diff failed: " .. table.concat(lines, "\n"), vim.log.levels.ERROR)
    return
  end
  local root = gh.root()
  local subjects = last_subjects(rev, base)
  local entries = {}
  for _, line in ipairs(lines) do
    local status, file = line:match("^(%S+)\t(.+)$")
    local filename = root .. "/" .. file
    table.insert(entries, {
      filename = filename,
      module = string.format("%s %s ", status, file),
      text = subjects[file] or gh.log(base or "HEAD", 1, "%s", filename),
    })
  end
  return entries
end

local function close_diff_wins()
  for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
    local buf = vim.api.nvim_win_get_buf(win)
    local file = vim.b[buf].gitutils_file
    if file then
      vim.api.nvim_win_set_buf(win, vim.fn.bufadd(file))
    elseif vim.b[buf].gitutils_diff and #vim.api.nvim_tabpage_list_wins(0) > 1 then
      vim.api.nvim_win_close(win, true)
    end
  end
  vim.cmd("diffoff!")
end

M.diffthis = function()
  gh.prompt_rev("Diff against: ", function(rev)
    close_diff_wins()
    diff_buf(rev)
  end)
end

M.diff = function(rev, base, offset)
  local function diff_repo(rev)
    local entries = collect_files(rev, base)
    if not entries then return end
    if #entries == 0 then
      vim.notify("Gitutils: no diff against " .. rev, vim.log.levels.WARN)
      return
    end
    close_diff_wins()
    vim.fn.setqflist({}, "r", {
      items = entries,
      context = {
        gitutils_rev = rev,
        gitutils_base = base,
        gitutils_offset = offset,
      },
    })
    vim.cmd("copen")
    vim.cmd("cfirst")
    diff_buf(rev, base)
  end
  if rev then
    diff_repo(rev)
  else
    gh.prompt_rev("Diff repo against: ", diff_repo)
  end
end

M.diffpast = function(dir, count)
  local sign = dir == "next" and -1 or 1
  local qf = vim.fn.getqflist({ context = 0 })
  local current = type(qf.context) == "table" and qf.context.gitutils_offset or 0
  local offset = math.max(0, current + sign * math.max(count or 1, 1))
  if offset == current and sign < 0 then return end
  M.diff("HEAD~" .. offset, offset > 0 and "HEAD~" .. (offset - 1) or nil, offset)
end

M.qf_diff = function(dir, count)
  local sign = ({ next = 1, prev = -1 })[dir]
  if not sign then return end
  local qf = vim.fn.getqflist({ idx = 0, size = 0, context = 0 })
  local rev = type(qf.context) == "table" and qf.context.gitutils_rev
  if not rev then return end
  local target = math.max(1, math.min(qf.size, qf.idx + sign * math.max(count or 1, 1)))
  if target == qf.idx then return end
  close_diff_wins()
  vim.cmd("cc " .. target)
  diff_buf(rev, qf.context.gitutils_base)
end

return M
