-- SVN 强制覆盖到远端：svn revert -R + svn update（丢弃版本化文件的本地修改）
-- 作用于当前文件所在目录；完成后自动刷新当前 buffer
-- 跨平台：Windows 用 PowerShell 串联；mac/Linux 用 /bin/bash（svn 由 brew 提供，PATH 见 lua/system/macos.lua）

local util = require('utils.overseer_util')

local M = {}

--- 取 svn info 的单个字段（svn 不可用 / 非工作副本时返回 nil）
--- @param dir string
--- @param item string 'wc-root' | 'revision' | 'url'
--- @return string|nil
local function svn_info_item(dir, item)
  local ok, out = pcall(vim.fn.system, { 'svn', 'info', '--show-item', item, dir })
  if not ok or vim.v.shell_error ~= 0 or type(out) ~= 'string' then
    return nil
  end
  local value = vim.trim(out)
  if value == '' then
    return nil
  end
  return value
end

--- 工作副本根目录（用于在确认框里说明作用范围）
function M.wc_root(dir)
  return svn_info_item(dir, 'wc-root')
end

--- 当前目录的 revision
function M.revision(dir)
  return svn_info_item(dir, 'revision')
end

--- 当前目录对应的远端 URL
function M.url(dir)
  return svn_info_item(dir, 'url')
end

return {
  name = 'SVN 强制覆盖',
  desc = 'svn revert -R + update（丢弃本地所有更改）当前文件所在目录',
  -- 导出探测函数，供 keymap 在二次确认里显示目标目录 / 远端 / revision
  helpers = M,
  builder = function()
    -- 用 buffer 名判断：空 buffer 时 expand('%:p:h') 会回落成 cwd，可能误 revert 整个目录
    local bufname = vim.api.nvim_buf_get_name(0)
    if bufname == '' then
      return util.fail_task('SVN 强制覆盖', '当前 buffer 没有对应文件，无法定位目录')
    end
    local cwd = vim.fn.fnamemodify(bufname, ':h')
    local missing = util.require_exe('SVN 强制覆盖', 'svn', '请安装 Subversion（macOS: brew install subversion）')
    if missing then
      return missing
    end

    -- 路径统一为正斜杠并转义单引号
    local q = (cwd:gsub('\\', '/')):gsub("'", "''")
    local cmd
    if util.is_win() then
      -- revert 成功才 update；失败则写错误并退出
      cmd = vim.list_extend(util.pwsh(), {
        '-Command',
        table.concat({
          "$ErrorActionPreference = 'Stop'",
          "svn revert -R '" .. q .. "'",
          "if ($LASTEXITCODE -ne 0) { Write-Error 'svn revert 失败，已中止 update'; exit 1 }",
          "svn update '" .. q .. "'",
          'exit $LASTEXITCODE',
        }, '; '),
      })
    else
      cmd = { '/bin/bash', '-c', ("svn revert -R '%s' && svn update '%s'"):format(q, q) }
    end
    return {
      cmd = cmd,
      cwd = cwd,
      name = 'SVN 强制覆盖',
      components = { 'default', 'reload_current_buffer' },
    }
  end,
}
