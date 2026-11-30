--- 微信小程序开发工具集成：路径 / 项目识别 / cli 定位等公共逻辑
local M = {}

-- 从当前目录向上查找包含 project.config.json 的项目根目录
-- 起点优先用当前 buffer 所在目录，其次 cwd（从子目录打开文件时也能命中）
function M.project_root()
  local roots = require('utils.overseer_util').search_roots()
  for _, start in ipairs(roots) do
    local found = vim.fs.find('project.config.json', { upward = true, type = 'file', path = start, limit = 1 })
    if #found > 0 then
      return vim.fs.dirname(found[1])
    end
  end
  return nil
end

function M.is_miniprogram()
  return M.project_root() ~= nil
end

-- 读取 project.config.json 里的 appid
function M.appid(root)
  root = root or M.project_root()
  if not root then
    return nil
  end
  local f = root .. '/project.config.json'
  local ok, data = pcall(vim.json.decode, table.concat(vim.fn.readfile(f), '\n'))
  if ok and data and data.appid then
    return data.appid
  end
  return nil
end

-- 定位微信开发者工具 cli；可用环境变量 WX_CLI 覆盖
-- Windows 是 cli.bat；macOS 是 app 包内的可执行 cli（无扩展名）
function M.cli()
  local env = vim.fn.getenv('WX_CLI')
  if env and env ~= '' and vim.fn.filereadable(env) == 1 then
    return env
  end
  local candidates = {
    -- Windows
    'C:/Program Files (x86)/Tencent/微信web开发者工具/cli.bat',
    'C:/Program Files/Tencent/微信web开发者工具/cli.bat',
    'C:/Program Files (x86)/Tencent/微信开发者工具/cli.bat',
    'C:/Program Files/Tencent/微信开发者工具/cli.bat',
    vim.fn.expand('~/AppData/Local/微信开发者工具/cli.bat'),
    -- macOS
    '/Applications/wechatwebdevtools.app/Contents/MacOS/cli',
    '/Applications/微信开发者工具.app/Contents/MacOS/cli',
    vim.fn.expand('~/Applications/wechatwebdevtools.app/Contents/MacOS/cli'),
    -- Linux（官方无 GUI 版时常见的手动放置位置）
    '/opt/wechat-devtools/bin/cli',
  }
  for _, p in ipairs(candidates) do
    if vim.fn.filereadable(p) == 1 then
      return p
    end
  end
  return nil
end

-- cli 是否可直接执行（macOS/Linux 是脚本，Windows 是 .bat）
function M.is_win()
  return vim.fn.has('win32') == 1
end

--- 构造执行开发者工具 CLI 的命令
--- Windows 上 cli 是 cli.bat，jobstart 不能直接执行 .bat，必须经 PowerShell（& + 引号）；
--- macOS/Linux 的 cli 是自带 shebang 的可执行脚本，直接跑即可。
--- @param argv string[] 完整命令（首项为 cli 路径）
--- @return string[] cmd
function M.cmd(argv)
  if M.is_win() then
    return require('utils.overseer_util').ps_run(argv)
  end
  return argv
end

-- 给路径加 shell 单引号（用于 bash -lc 拼接）
function M.shq(s)
  return "'" .. (s:gsub("'", "'\\''")) .. "'"
end

-- 预览二维码图片的临时路径
function M.qr_path()
  return vim.fn.tempname() .. '.png'
end

-- miniprogram-ci 代码上传密钥路径：优先 WX_CI_KEY，其次项目根下 private.<appid>.key
function M.ci_key(root)
  root = root or M.project_root()
  local env = vim.fn.getenv('WX_CI_KEY')
  if env and env ~= '' then
    return env
  end
  if root then
    local appid = M.appid(root)
    if appid then
      local p = root .. '/private.' .. appid .. '.key'
      if vim.fn.filereadable(p) == 1 then
        return p
      end
    end
  end
  return nil
end

return M
