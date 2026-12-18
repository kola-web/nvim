-- 窗口标题
-- 规则：优先显示最近一个 package.json 里的 name；
--       没有（或没有 name 字段）时，退化为「根目录 + 往上两级」的文件夹名，形如 project/dayieryuan/miniprogram
local M = {}

local SEP = '/'

-- 按 package.json 路径缓存解析结果，false 表示「读过但没有可用 name」
local pkg_cache = {}

---@param path string
---@return string?
local function pkg_name(path)
  local cached = pkg_cache[path]
  if cached ~= nil then
    return cached or nil
  end
  local name
  if vim.fn.filereadable(path) == 1 then
    local ok, data = pcall(vim.json.decode, table.concat(vim.fn.readfile(path), '\n'))
    if ok and type(data) == 'table' and type(data.name) == 'string' and data.name ~= '' then
      name = data.name
    end
  end
  pkg_cache[path] = name or false
  return name
end

---从 dir 往上找最近的 package.json，跳过 node_modules 里的第三方包
---@param dir string
---@return string?
local function nearest_pkg(dir)
  local cur = dir
  while cur and cur ~= '' do
    local p = vim.fs.joinpath(cur, 'package.json')
    if vim.fn.filereadable(p) == 1 and not p:find('[/\\]node_modules[/\\]') then
      return p
    end
    local parent = vim.fs.dirname(cur)
    if not parent or parent == cur then
      return nil
    end
    cur = parent
  end
end

---@param bufnr integer
---@return string
function M.label(bufnr)
  local file = vim.api.nvim_buf_get_name(bufnr)
  local dir = file ~= '' and vim.fs.dirname(file) or vim.fn.getcwd()
  if dir == '' then
    dir = vim.fn.getcwd()
  end

  -- 1) 最近的 package.json（monorepo 里就是当前子包的 name）
  local pkg = nearest_pkg(dir)
  local name = pkg and pkg_name(pkg)
  if name then
    return name
  end

  -- 2) 兜底：根目录 + 往上两级文件夹名
  local root = vim.fs.root(dir, { '.git', '.svn' }) or dir
  local parts = {}
  local cur = root
  for _ = 1, 3 do
    local base = vim.fs.basename(cur)
    if not base or base == '' then
      break
    end
    table.insert(parts, 1, base)
    local parent = vim.fs.dirname(cur)
    if parent == cur then
      break
    end
    cur = parent
  end
  return table.concat(parts, SEP)
end

local function update()
  local buf = vim.api.nvim_get_current_buf()
  local ok, label = pcall(M.label, buf)
  if not (ok and type(label) == 'string' and label ~= '') then
    label = 'NVIM'
  end
  local file = vim.api.nvim_buf_get_name(buf)
  vim.o.titlestring = file ~= '' and (label .. ' — ' .. vim.fs.basename(file)) or label
end

vim.opt.title = true

vim.api.nvim_create_autocmd({ 'BufEnter', 'WinEnter', 'BufFilePost', 'DirChanged', 'VimResume', 'VimSuspend' }, {
  group = vim.api.nvim_create_augroup('kola-window-title', { clear = true }),
  callback = update,
})

-- package.json 被改过就丢掉缓存，下次进 buffer 重新读
vim.api.nvim_create_autocmd('BufWritePost', {
  group = 'kola-window-title',
  pattern = 'package.json',
  callback = function(args)
    pkg_cache[vim.api.nvim_buf_get_name(args.buf)] = nil
    update()
  end,
})

update()

return M
