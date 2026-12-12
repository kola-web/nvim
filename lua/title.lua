-- 终端窗口标题：目录名（或 package.json 里的 name）
--
-- Neovim 0.13 的 TUI 只有在 terminfo 提供 tsl / fsl（to_status_line /
-- from_status_line）时才会往终端写标题（见 src/nvim/tui/tui.c 的 can_set_title），
-- 拿不到就一个字节都不发 —— 0.12 里那种硬编码兜底没有了。
-- 所以这里双管齐下：
--   1) 'title' / 'titlestring'：给 GUI / 外部 UI，以及将来 terminfo 正常时用
--   2) 自己往 stdout 写 OSC 2：不管 terminfo 有没有 tsl，终端都能改标题
local M = {}

vim.opt.title = true

-- 从指定目录向上查找 package.json，返回解析后的 name（找不到返回 nil）
local function find_package_name(start_dir)
  local dir = start_dir
  while dir and dir ~= '' do
    local fd = io.open(dir .. '/package.json', 'r')
    if fd then
      local content = fd:read('*a')
      fd:close()
      local ok, data = pcall(vim.json.decode, content)
      if ok and type(data) == 'table' and type(data.name) == 'string' then
        return data.name
      end
    end
    local parent = vim.fn.fnamemodify(dir, ':h')
    if parent == dir then
      break
    end
    dir = parent
  end
  return nil
end

-- 生成「爷爷/父/当前」三级名称
local function three_level_name(cwd)
  local cur = vim.fn.fnamemodify(cwd, ':t')
  local parent = vim.fn.fnamemodify(cwd, ':h:t')
  local grand = vim.fn.fnamemodify(cwd, ':h:h:t')

  local parts = {}
  for _, p in ipairs({ grand, parent, cur }) do
    if p ~= '' and p ~= '/' then
      table.insert(parts, p)
    end
  end
  return table.concat(parts, '/')
end

-- 标题里混进控制字符会把终端搞乱（OSC 用 BEL 收尾）
local function sanitize(s)
  return (s:gsub('[%z\1-\31\127]', ' '))
end

--- 生成设置标题的转义序列
---@param title string
---@return string
function M.osc(title)
  title = sanitize(title)
  if vim.env.TMUX then
    -- tmux / screen 需要 passthrough 包裹（tmux 3.3+ 需 allow-passthrough on）
    return '\027Ptmux;\027]2;' .. title .. '\007\027\\'
  elseif vim.env.STY then
    return '\027P\027]2;' .. title .. '\007\027\\'
  end
  return '\027]2;' .. title .. '\007'
end

--- 直接写标题到终端；force 仅用于测试（无 UI 时也写）
---@param title string
---@param force? boolean
---@return boolean
function M.push(title, force)
  if not force and #vim.api.nvim_list_uis() == 0 then
    return false -- headless 下别往 stdout 里灌转义序列，会污染管道输出
  end
  return (pcall(function()
    io.stdout:write(M.osc(title))
    io.stdout:flush()
  end))
end

function M.set_title()
  local cwd = vim.fn.getcwd()
  local name = find_package_name(cwd) or three_level_name(cwd)
  if name == '' then
    return
  end
  vim.opt.titlestring = name
  M.push(name)
end

vim.api.nvim_create_autocmd({ 'VimEnter', 'BufEnter', 'DirChanged' }, {
  callback = M.set_title,
})

return M
