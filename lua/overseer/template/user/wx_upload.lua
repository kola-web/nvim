-- wx upload：上传体验版
-- 平台差异全部收敛在 wx.cmd()：Windows 的 cli.bat 经 PowerShell 解析，macOS 直接执行
-- 注：原 condition.callback 不是 overseer 支持的写法（只认 filetype / dir），已移除；
--     不在小程序项目里触发时由 builder 返回 FAILURE 任务并给出原因。

local wx = require('utils.wx')
local util = require('utils.overseer_util')

return {
  name = 'wx upload',
  desc = '微信开发者工具：上传体验版（需已登录 + 开启服务端口）',
  params = {
    version = { type = 'string', default = '1.0.0', desc = '版本号' },
    desc = { type = 'string', default = 'auto upload', desc = '版本备注（必填）' },
  },
  builder = function(params)
    local root = wx.project_root()
    if not root then
      return util.fail_task('wx upload', '当前目录不是小程序项目（缺少 project.config.json）')
    end
    local cli = wx.cli()
    if not cli then
      return util.fail_task('wx upload', '未找到微信开发者工具 CLI，请设置环境变量 WX_CLI 指向 cli.bat / Contents/MacOS/cli')
    end

    return {
      cmd = wx.cmd({ cli, 'upload', '--project', root, '--lang', 'zh', '-v', params.version, '-d', params.desc }),
      name = 'wx upload',
      components = { 'default' },
    }
  end,
}
