-- wx build-npm：触发 npm 构建
-- 平台差异全部收敛在 wx.cmd()：Windows 的 cli.bat 经 PowerShell 解析，macOS 直接执行
-- 注：原 condition.callback 不是 overseer 支持的写法（只认 filetype / dir），已移除。

local wx = require('utils.wx')
local util = require('utils.overseer_util')

return {
  name = 'wx build-npm',
  desc = '微信开发者工具：触发 npm 构建（需开启服务端口）',
  builder = function()
    local root = wx.project_root()
    if not root then
      return util.fail_task('wx build-npm', '当前目录不是小程序项目（缺少 project.config.json）')
    end
    local cli = wx.cli()
    if not cli then
      return util.fail_task('wx build-npm', '未找到微信开发者工具 CLI，请设置环境变量 WX_CLI 指向 cli.bat / Contents/MacOS/cli')
    end

    return {
      cmd = wx.cmd({ cli, 'build-npm', '--project', root, '--lang', 'zh' }),
      name = 'wx build-npm',
      components = { 'default' },
    }
  end,
}
