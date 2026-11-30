-- compile scss 任务：用 sass 编译当前 buffer 的 .scss 文件到同名 .css
-- 触发：<leader>xpc（仅 scss buffer 生效）
-- 跨平台：装过 sass 就直接跑（Windows 的 sass.cmd 经 PowerShell 解析）；没装则退回 npx --yes sass
-- 输出：overseer buffer；失败弹通知

local util = require('utils.overseer_util')

return {
  name = 'compile scss',
  desc = '用 sass 编译当前 buffer 的 scss 文件',
  condition = {
    filetype = { 'scss' },
  },
  builder = function()
    local file = vim.api.nvim_buf_get_name(0)
    if file == '' or not file:match('%.scss$') then
      return util.fail_task('compile scss', '当前 buffer 不是 scss 文件')
    end
    local out = file:gsub('%.scss$', '.css')
    -- 本机没装 sass 时自动退回 npx --yes sass（两平台一致）
    local cmd = util.run_or_npx('compile scss', 'sass', 'sass', { '--no-source-map', file, out }, '请安装 sass（npm i -g sass）')
    return {
      cmd = cmd,
      cwd = vim.fs.dirname(file),
      components = {
        'default',
        { 'on_complete_notify', statuses = { 'FAILURE' } },
      },
    }
  end,
}
