-- 判断当前 buffer 属于哪种版本控制工作副本（git / svn）
-- 从文件所在目录逐级向上找 .git / .svn 标记；同一个目录里同时存在时以 git 为准。
-- 结果按目录缓存，保存文件或切目录时失效，避免每次重绘状态栏都做系统调用。
local M = {}

local cache = {}

local function find_marker(dir)
  local d = vim.fs.normalize(dir)
  while d and d ~= '' do
    if vim.uv.fs_stat(vim.fs.joinpath(d, '.git')) then
      return 'git'
    end
    if vim.uv.fs_stat(vim.fs.joinpath(d, '.svn')) then
      return 'svn'
    end
    local parent = vim.fs.dirname(d)
    if not parent or parent == d then
      break
    end
    d = parent
  end
  return nil
end

--- @param bufnr? integer
--- @return 'git' | 'svn' | nil
function M.kind(bufnr)
  bufnr = (bufnr == nil or bufnr == 0) and vim.api.nvim_get_current_buf() or bufnr
  if not vim.api.nvim_buf_is_valid(bufnr) then
    return nil
  end

  local name = vim.api.nvim_buf_get_name(bufnr)
  if name == '' then
    return nil
  end

  local dir = vim.fs.dirname(vim.fn.fnamemodify(name, ':p'))
  local hit = cache[dir]
  if hit ~= nil then
    return hit or nil
  end

  local kind = find_marker(dir) or false
  cache[dir] = kind
  return kind or nil
end

function M.clear()
  cache = {}
end

--- lualine 组件：当前文件属于 git / svn 工作副本时显示对应徽标
function M.lualine()
  return {
    function()
      local kind = M.kind()
      if kind == 'git' then
        return 'Git'
      elseif kind == 'svn' then
        return 'SVN'
      end
      return ''
    end,
    color = function()
      local kind = M.kind()
      if kind == 'git' then
        return 'DiagnosticOk'
      elseif kind == 'svn' then
        return 'DiagnosticInfo'
      end
    end,
    cond = function()
      return M.kind() ~= nil
    end,
  }
end

vim.api.nvim_create_autocmd({ 'BufWritePost', 'DirChanged' }, {
  group = vim.api.nvim_create_augroup('VcsKindCache', { clear = true }),
  callback = function()
    cache = {}
  end,
})

return M
