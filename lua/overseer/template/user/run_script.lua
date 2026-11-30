-- 运行当前文件脚本（<leader>xr / <leader>xo 中的 run script）
-- 按 buffer 文件类型查表分派运行器；未匹配类型 → FAILURE 任务（builder 返回 nil 会触发 E5108）
--
-- 跨平台要点：
--   · Windows 的 npx 是 npx.cmd、.sh 需要 Git Bash 的 bash，jobstart 都不能直接执行/直接跑
--   · gcc/g++ 在 Windows 上不能靠 bash 串联编译+运行，改用 PowerShell
--   · 运行器缺失时统一给可读提示，而不是 E475/E903

local util = require('utils.overseer_util')

local COMPONENTS = {
  { 'on_output_quickfix', set_diagnostics = true, open = true },
  'on_result_diagnostics',
  'on_exit_set_status',
  { 'on_complete_dispose', require_view = { 'SUCCESS', 'FAILURE' } },
  'unique',
  'restart_on_save',
}

--- 组装任务定义
--- @param cmd string[]
--- @return table task_defn
local function task(cmd)
  return { cmd = cmd, components = COMPONENTS }
end

--- 直接执行型运行器：首项必须是可执行程序，缺失就返回失败任务
--- @param prog string
--- @param args string[]
--- @param hint string|nil
--- @return table task_defn
local function run(prog, args, hint)
  local missing = util.require_exe('run script', prog, hint)
  if missing then
    return missing
  end
  local cmd = { prog }
  vim.list_extend(cmd, args)
  return task(cmd)
end

return {
  name = 'run script',
  builder = function()
    local file = vim.fn.expand('%:p')
    local ft = vim.bo.filetype
    local is_win = util.is_win()
    -- Windows 下 gcc 产物是 .exe；mac/Linux 无后缀
    local out = file:gsub('%.[^.]*$', is_win and '.exe' or '')

    if ft == 'sh' then
      -- Windows 上 .sh 依赖 Git Bash；mac/Linux 的 /bin/bash 一定能用
      if is_win then
        return run('bash', { file }, 'Windows 跑 .sh 需要 Git for Windows（bash 加入 PATH）')
      end
      return run('/bin/bash', { file })
    elseif ft == 'go' then
      return run('go', { 'run', file })
    elseif ft == 'python' then
      -- macOS 12+ 只有 python3；Windows 下 python 通常来自官方安装包
      local python = 'python'
      if vim.fn.executable('python') ~= 1 and vim.fn.executable('python3') == 1 then
        python = 'python3'
      end
      return run(python, { file }, '请安装 Python（或确保 python/python3 在 PATH）')
    elseif ft == 'javascript' then
      return run('node', { file }, '请安装 Node.js')
    elseif ft == 'typescript' then
      -- Windows 的 npx 是 .cmd，必须经 PowerShell 解析；mac 直接执行
      if is_win then
        local missing = util.require_exe('run script', 'npx', '请安装 Node.js/npm')
        if missing then
          return missing
        end
        return task(util.ps_run({ 'npx', '--yes', 'tsx', file }))
      end
      return run('npx', { '--yes', 'tsx', file }, '请安装 Node.js/npm')
    elseif ft == 'c' or ft == 'cpp' then
      local compiler = ft == 'c' and 'gcc' or 'g++'
      if is_win then
        local missing = util.require_exe('run script', compiler, '请安装 MinGW-w64 / MSYS2 并加入 PATH')
        if missing then
          return missing
        end
        -- 编译成功才运行产物
        local sh = ('& %s %s -o %s; if ($LASTEXITCODE -eq 0) { & %s }'):format(
          compiler,
          util.ps_quote(file),
          util.ps_quote(out),
          util.ps_quote(out)
        )
        return task(vim.list_extend(util.pwsh(), { '-Command', sh }))
      end
      local missing = util.require_exe('run script', compiler, '请安装 gcc/g++（macOS: xcode-select --install）')
      if missing then
        return missing
      end
      return task({ '/bin/bash', '-c', ('%s "%s" -o "%s" && "%s"'):format(compiler, file, out, out) })
    elseif ft == 'ruby' then
      return run('ruby', { file }, '请安装 Ruby')
    elseif ft == 'lua' then
      -- 零依赖：用 nvim 自身 headless 执行 lua 脚本（脚本内可用 nvim API）
      -- 路径用 Lua 字符串字面量传入，避免空格/反斜杠被 -c 解析坏
      -- 末尾 -c qa 确保执行完自动退出，否则任务会一直挂起
      return task({
        vim.v.progpath:gsub('\\', '/'),
        '--headless',
        '-c',
        ('lua assert(loadfile(%q))()'):format(file),
        '-c',
        'qa!',
      })
    end
    -- 未配置运行器：明确失败，避免返回 nil 触发 E5108
    return util.fail_task('run script', ('未支持的文件类型: %s（可在 lua/overseer/template/user/run_script.lua 里补充）'):format(ft))
  end,
  condition = {
    filetype = { 'sh', 'python', 'go', 'javascript', 'typescript', 'c', 'cpp', 'ruby', 'lua' },
  },
}
