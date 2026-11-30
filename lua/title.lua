vim.opt.title = true

-- 从指定目录向上查找 package.json，返回解析后的 name（找不到返回 nil）
local function find_package_name(start_dir)
  local dir = start_dir
  while dir and dir ~= '' do
    local package_path = dir .. '/package.json'
    local fd = io.open(package_path, 'r')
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
  local cur = vim.fn.fnamemodify(cwd, ':t') -- 当前文件夹名
  local parent = vim.fn.fnamemodify(cwd, ':h:t') -- 父文件夹名
  local grand = vim.fn.fnamemodify(cwd, ':h:h:t') -- 爷爷文件夹名

  -- 过滤掉根目录等空值情况
  local parts = {}
  if grand ~= '' and grand ~= '/' then
    table.insert(parts, grand)
  end
  if parent ~= '' and parent ~= '/' then
    table.insert(parts, parent)
  end
  if cur ~= '' and cur ~= '/' then
    table.insert(parts, cur)
  end

  return table.concat(parts, '/')
end

local function set_title()
  local cwd = vim.fn.getcwd()
  local name = find_package_name(cwd)
  if name then
    vim.opt.titlestring = name
  else
    vim.opt.titlestring = three_level_name(cwd)
  end
end

vim.api.nvim_create_autocmd({ 'VimEnter', 'BufEnter', 'DirChanged' }, {
  callback = set_title,
})
