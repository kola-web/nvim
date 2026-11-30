-- wx preview：生成预览二维码并自动打开
-- Windows 用 PowerShell（& + 引号）执行 cli.bat；macOS/Linux 直接执行 cli 脚本并 open/xdg-open
-- 注：原 condition.callback 不是 overseer 支持的写法（只认 filetype / dir），已移除；
--     不在小程序项目里触发时由 builder 返回 FAILURE 任务并给出原因。

local wx = require('utils.wx')
local util = require('utils.overseer_util')

return {
  name = 'wx preview',
  desc = '微信开发者工具：生成预览二维码图片并自动打开（需已登录 + 开启服务端口）',
  builder = function()
    local root = wx.project_root()
    if not root then
      return util.fail_task('wx preview', '当前目录不是小程序项目（缺少 project.config.json）')
    end
    local cli = wx.cli()
    if not cli then
      return util.fail_task('wx preview', '未找到微信开发者工具 CLI，请设置环境变量 WX_CLI 指向 cli.bat / Contents/MacOS/cli')
    end

    local qr = wx.qr_path()
    local cmd
    if wx.is_win() then
      -- 先取二维码，成功后用系统默认看图应用打开
      local sh = ('& %s preview --project %s --lang zh --qr-format image --qr-output %s; if ($LASTEXITCODE -eq 0) { Start-Process %s }'):format(
        util.ps_quote(cli),
        util.ps_quote(root),
        util.ps_quote(qr),
        util.ps_quote(qr)
      )
      cmd = vim.list_extend(util.pwsh(), { '-Command', sh })
    else
      local opener = vim.fn.has('macunix') == 1 and 'open' or 'xdg-open'
      local sh = vim.trim(table.concat({
        wx.shq(cli) .. ' preview --project ' .. wx.shq(root) .. ' --lang zh --qr-format image --qr-output ' .. wx.shq(qr),
        '&& ' .. opener .. ' ' .. wx.shq(qr),
      }, ' '))
      cmd = { '/bin/bash', '-c', sh }
    end

    return {
      cmd = cmd,
      name = 'wx preview',
      components = { 'default' },
    }
  end,
}
