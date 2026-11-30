-- SVN 强制覆盖到远端：svn revert -R + svn update（丢弃版本化文件的本地修改）
-- 作用于当前文件所在目录；完成后自动刷新当前 buffer
-- 跨平台：Windows 用 PowerShell 串联；mac/Linux 用 /bin/bash（svn 由 brew 提供，PATH 见 lua/system/macos.lua）

local util = require('utils.overseer_util')

return {
  name = 'SVN 强制覆盖',
  desc = 'svn revert -R + update（丢弃本地所有更改）当前文件所在目录',
  builder = function()
    local cwd = vim.fn.expand('%:p:h')
    if cwd == '' then
      return util.fail_task('SVN 强制覆盖', '没有打开文件，无法定位目录')
    end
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
