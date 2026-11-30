-- overseer 任务公共工具
-- 背景: overseer 的 build_task_args 对 builder() 返回值不做 nil 检查（template.lua:271）
--       run_task 快捷方式下 builder 返回 nil 会直接 E5108 崩溃。
--       因此 builder 永远不能返回 nil：找不到目标时应返回"立即失败"的任务。

local M = {}

--- 当前是否 Windows
--- @return boolean
function M.is_win()
  return vim.fn.has('win32') == 1
end

--- pwsh 命令前缀：{ 真实pwsh路径, -NoLogo, -NoProfile }，后续追加 -Command / -File 参数
--- 仅 Windows 可用：Windows 上 pwsh 若为 Microsoft Store 别名，jobstart 无法直接执行（E475），必须用真实路径
--- macOS/Linux/WSL 请走各自的 bash 分支（调用方均以 vim.fn.has('win32') 保护）
function M.pwsh()
  assert(vim.fn.has('win32') == 1, 'utils.overseer_util.pwsh 仅支持 Windows')
  return { require('utils.pwsh').get(), '-NoLogo', '-NoProfile' }
end

--- PowerShell 单参数加引号：双引号内转义反引号/双引号/美元符，避免路径里的特殊字符被展开
--- @param s string
--- @return string
function M.ps_quote(s)
  local esc = tostring(s)
    :gsub('`', '``')
    :gsub('"', '`"')
    :gsub('%$', '`$')
  return '"' .. esc .. '"'
end

--- 用 PowerShell 执行一条外部命令（Windows 专用）
--- 场景：cli.bat / npx.cmd 这类 .bat/.cmd 无法被 jobstart 直接执行，必须经 shell 解析
--- @param argv string[] 命令与参数（首个元素为程序）
--- @return string[] cmd jobstart 可用的命令表
function M.ps_run(argv)
  local parts = {}
  for _, a in ipairs(argv) do
    table.insert(parts, M.ps_quote(a))
  end
  -- 首项用 & 调用（路径含空格/括号时必须）
  return vim.list_extend(M.pwsh(), { '-Command', '& ' .. table.concat(parts, ' ') })
end

--- 检查外部命令是否存在；不存在时返回可直接 return 的失败任务
--- @param name string 任务名
--- @param prog string 可执行名（如 'pnpm'）
--- @param hint string|nil 缺失时的补充说明（安装方式等）
--- @return table|nil 缺失时返回 fail_task 结果，存在时返回 nil
function M.require_exe(name, prog, hint)
  if vim.fn.executable(prog) == 1 then
    return nil
  end
  local msg = ('未找到命令 %s（PATH 中不可执行）'):format(prog)
  if hint then
    msg = msg .. '；' .. hint
  end
  vim.notify(('[' .. name .. '] ' .. msg), vim.log.levels.ERROR)
  return M.fail_task(name, msg)
end

--- 构造一个立即失败的任务（输出错误信息 → 退出码 1 → 弹 FAILURE 通知）
--- @param name string 任务名
--- @param msg string 错误信息
--- @return table task_defn
function M.fail_task(name, msg)
  local cmd
  if vim.fn.has('win32') == 1 then
    cmd = vim.list_extend(M.pwsh(), { '-Command', ("Write-Error '%s'; exit 1"):format(msg:gsub("'", "''")) })
  else
    -- bash 双引号内需要转义 \ " ` $，否则路径/信息里的特殊字符会被 shell 展开
    local esc = msg
      :gsub('\\', '\\\\')
      :gsub('"', '\\"')
      :gsub('`', '\\`')
      :gsub('%$', '\\$')
    cmd = { '/bin/bash', '-c', ('echo "%s" >&2; exit 1'):format(esc) }
  end
  return {
    cmd = cmd,
    name = name,
    components = {
      'default',
      { 'on_complete_notify', statuses = { 'FAILURE' } },
    },
  }
end

-- ==== 项目 dist 脚本解析（「提交图片」/「打包上线」共用）====
-- 原来两个模板各自实现一遍、且只看 cwd（+上一层），mac 上极易扑空。
-- 统一规则：buffer 所在目录 → cwd，各自向上逐级查找，命中即返回。

--- 向上查找的最大层级，避免从很深的路径一路爬到 / 去找脚本
M.MAX_UP = 6

--- 平台对应的脚本名
--- @return string want 本系统要执行的脚本名
--- @return string other 另一个平台的脚本名
function M.dist_names()
  local is_win = vim.fn.has('win32') == 1
  return is_win and 'dist.ps1' or 'dist.sh', is_win and 'dist.sh' or 'dist.ps1'
end

--- 目录绝对化并去掉末尾斜杠（:p 处理目录会带 /，joinpath 后会出现双斜杠）
--- @param dir string
--- @return string
function M.normalize_dir(dir)
  local abs = vim.fn.fnamemodify(dir, ':p')
  if #abs > 1 then
    abs = abs:gsub('/+$', '')
  end
  return abs
end

--- 从 start 向上逐级查找文件名（含 start 自身），到 home / home 上一级 / 根目录即停
--- @param start string 起始目录
--- @param name string 目标文件名
--- @return string|nil 命中文件的绝对路径
function M.find_up(start, name)
  if not start or start == '' then
    return nil
  end
  local home = M.normalize_dir(vim.fn.expand('~'))
  local cur = M.normalize_dir(start)
  for _ = 1, M.MAX_UP do
    local p = vim.fs.joinpath(cur, name)
    if vim.fn.filereadable(p) == 1 then
      return p
    end
    if cur == home or cur == vim.fs.dirname(home) or cur == '/' then
      return nil
    end
    local parent = vim.fs.dirname(cur)
    if not parent or parent == cur then
      return nil
    end
    cur = parent
  end
  return nil
end

--- 候选起点：当前 buffer 所在目录优先，其次 cwd
--- @return string[]
function M.search_roots()
  local roots = {}
  local bufname = vim.api.nvim_buf_get_name(0)
  if vim.bo.buftype == '' and bufname ~= '' then
    table.insert(roots, vim.fn.fnamemodify(bufname, ':p:h'))
  end
  table.insert(roots, vim.fn.getcwd())
  return roots
end

--- 优先用 PATH 里的命令，缺失时退回 npx --yes <pkg>（sass 这类 npm 工具常没全局装）
--- Windows 上 npx 是 .cmd，需经 PowerShell 解析
--- @param name string 任务名（失败提示用）
--- @param prog string 首选可执行名（如 'sass'）
--- @param pkg string npx 包名（如 'sass'）
--- @param args string[] 程序参数
--- @param hint string|nil 都不可用时的补充说明
--- @return string[] cmd jobstart 可用的命令表（失败时为 fail_task 的结果）
function M.run_or_npx(name, prog, pkg, args, hint)
  if vim.fn.executable(prog) == 1 then
    local argv = vim.list_extend({ prog }, args)
    return M.is_win() and M.ps_run(argv) or argv
  end
  if vim.fn.executable('npx') == 1 then
    local argv = vim.list_extend({ 'npx', '--yes', pkg }, args)
    return M.is_win() and M.ps_run(argv) or argv
  end
  return M.fail_task(name, ('未找到 %s，也没有 npx；%s'):format(prog, hint or ('请安装 ' .. pkg)))
end

--- 解析本系统可执行的 dist 脚本
--- @return string|nil script 脚本绝对路径
--- @return string|nil err 未找到 / 系统不匹配的原因
function M.resolve_dist()
  local want, other = M.dist_names()
  local roots = M.search_roots()

  -- 1. 按系统找目标脚本（每个起点各自向上查找）
  for _, root in ipairs(roots) do
    local p = M.find_up(root, want)
    if p then
      return p
    end
  end

  -- 2. 只找到另一平台的脚本 → 说明系统不匹配
  for _, root in ipairs(roots) do
    local p = M.find_up(root, other)
    if p then
      return nil,
        ('当前系统为 %s，需要 %s，但只找到 %s（%s）'):format(vim.fn.has('win32') == 1 and 'Windows' or '非 Windows', want, other, p)
    end
  end

  -- 3. 都没有 → 列出查找起点，方便区分「脚本放错目录」还是「cwd 不对」
  return nil,
    ('未找到 %s（Windows 用 dist.ps1，其他系统用 dist.sh）。已从以下目录各向上查找 %d 层: %s'):format(
      want,
      M.MAX_UP,
      table.concat(roots, ' , ')
    )
end

--- 构造「执行项目 dist 脚本」的任务定义；找不到脚本时返回 FAILURE 任务（builder 不能返回 nil）
--- @param name string 任务名
--- @return table task_defn
function M.dist_task(name)
  local script, err = M.resolve_dist()
  if not script then
    vim.notify(err, vim.log.levels.ERROR)
    return M.fail_task(name, err)
  end

  local cmd
  if script:match('%.ps1$') then
    -- -ExecutionPolicy Bypass：回退到 Windows PowerShell 5.1 时默认策略可能是 Restricted，
    -- 直接 -File 跑 .ps1 会报「禁止运行脚本」；pwsh 7 与 5.1 都支持该参数
    cmd = vim.list_extend(M.pwsh(), { '-ExecutionPolicy', 'Bypass', '-File', script })
  else
    -- 绝对路径 /bin/bash：不依赖 PATH 里有没有 bash（GUI 启动的 nvim PATH 很窄）
    cmd = { '/bin/bash', script }
  end

  return {
    cmd = cmd,
    -- 任务 cwd 跟随脚本所在目录：脚本内 cd ./web_src 这类相对路径才会按项目根解析
    cwd = vim.fn.fnamemodify(script, ':h'),
    name = name,
    components = {
      'default',
      { 'on_complete_notify', statuses = { 'SUCCESS', 'FAILURE' } },
    },
  }
end

return M
