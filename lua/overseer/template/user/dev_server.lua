-- dev server 任务：在项目根目录运行 pnpm dev
-- 项目根 = 从 buffer 目录 / cwd 各自向上查找 package.json（从 src/ 子目录触发也能命中）
-- 输出：macOS/Linux 为终端 buffer（vite 彩色/spinner 正常显示）；Windows 因为 jobstart 不支持
--       pty，改用普通 buffer 收集输出（见 lua/user/overseer.lua 的 output.use_terminal）
-- 找不到 package.json / pnpm 不可执行 → fail_task 立即失败

local util = require('utils.overseer_util')

local M = {}

--- 从 start 向上查找包含 package.json 的目录
--- @param start string 起始目录
--- @return string|nil root
--- @return string|nil err
function M.find_root(start)
  local dir = util.normalize_dir(start)
  local home = util.normalize_dir(vim.fn.expand('~'))
  for _ = 1, util.MAX_UP do
    local p = vim.fs.joinpath(dir, 'package.json')
    if vim.fn.filereadable(p) == 1 then
      return dir
    end
    if dir == home or dir == vim.fs.dirname(home) or dir == '/' then
      break
    end
    local parent = vim.fs.dirname(dir)
    if not parent or parent == dir then
      break
    end
    dir = parent
  end
  return nil
end

--- 依次从 buffer 目录、cwd 解析项目根
--- @return string|nil root
--- @return string origins 参与查找的起点（用于错误提示）
function M.resolve()
  local roots = util.search_roots()
  for _, start in ipairs(roots) do
    local root = M.find_root(start)
    if root then
      return root
    end
  end
  return nil, table.concat(roots, ' , ')
end

return {
  name = 'dev server',
  desc = '在项目根目录运行 pnpm dev（Windows 为普通 buffer 输出，mac/Linux 为终端输出）',
  builder = function()
    local root, origins = M.resolve()
    if not root then
      return util.fail_task('dev server', ('未找到 package.json（已从 %s 各自向上查找）'):format(origins))
    end

    local missing = util.require_exe('dev server', 'pnpm', '请安装 pnpm（volta install pnpm / npm i -g pnpm）')
    if missing then
      return missing
    end

    -- Windows 的 pnpm 是 pnpm.cmd，jobstart 需经 PowerShell 解析；mac 直接执行 pnpm
    local cmd = util.is_win() and util.ps_run({ 'pnpm', 'dev' }) or { 'pnpm', 'dev' }
    return {
      cmd = cmd,
      cwd = root,
      components = {
        'default',
        -- 常驻任务：只在失败时通知，避免每次 Ctrl-C 都弹窗
        { 'on_complete_notify', statuses = { 'FAILURE' } },
      },
    }
  end,
}
