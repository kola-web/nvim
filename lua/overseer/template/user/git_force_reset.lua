-- Git 强制重置到远端：fetch origin + reset --hard origin/<当前分支>
-- 丢弃本地所有更改（未提交修改 + 本地已提交但不在远端的提交）
-- 用法：无参数，基于当前文件所在 git 仓库执行；完成后自动刷新当前 buffer
-- 跨平台：Windows 用 PowerShell 串联；mac/Linux 用 /bin/bash 串联（都不依赖登录 shell）

local util = require('utils.overseer_util')

local M = {}

--- 从目录向上查找 git 仓库根（存在 .git 即视为根）
--- @param start string
--- @return string|nil
function M.find_git_root(start)
  local dir = util.normalize_dir(start)
  local home = util.normalize_dir(vim.fn.expand('~'))
  for _ = 1, util.MAX_UP do
    if vim.fn.isdirectory(vim.fs.joinpath(dir, '.git')) == 1 or vim.fn.filereadable(vim.fs.joinpath(dir, '.git')) == 1 then
      return dir
    end
    if dir == home or dir == vim.fs.dirname(home) or dir == '/' then
      return nil
    end
    local parent = vim.fs.dirname(dir)
    if not parent or parent == dir then
      return nil
    end
    dir = parent
  end
  return nil
end

--- 取当前分支名（detached HEAD 时返回 nil）
--- @param root string
--- @return string|nil
function M.current_branch(root)
  local ok, out = pcall(vim.fn.system, { 'git', '-C', root, 'symbolic-ref', '--short', 'HEAD' })
  if not ok or vim.v.shell_error ~= 0 or type(out) ~= 'string' then
    return nil
  end
  local branch = vim.trim(out)
  if branch == '' or branch == 'HEAD' then
    return nil
  end
  return branch
end

return {
  name = 'Git 强制重置',
  desc = 'fetch + reset --hard origin/当前分支（丢弃本地所有更改）',
  -- 导出探测函数，供 keymap 在二次确认里显示目标仓库目录 / 分支
  helpers = M,
  builder = function()
    -- 用 buffer 名判断：空 buffer 时 expand('%:p') 会回落成 cwd，可能误 reset 整个目录
    local filepath = vim.api.nvim_buf_get_name(0)
    if filepath == '' then
      return util.fail_task('Git 强制重置', '当前 buffer 没有对应文件，无法定位 git 仓库')
    end
    local root = M.find_git_root(vim.fn.fnamemodify(filepath, ':h'))
    if not root then
      return util.fail_task('Git 强制重置', '未找到 git 仓库（向上遍历无 .git）')
    end
    local missing = util.require_exe('Git 强制重置', 'git', '请安装 Git 并加入 PATH')
    if missing then
      return missing
    end

    local branch = M.current_branch(root)
    if not branch then
      return util.fail_task('Git 强制重置', '无法确定当前分支（detached HEAD 或 git 执行失败），已中止')
    end

    -- 路径统一为正斜杠并转义单引号，避免 shell 引号问题
    local q = (root:gsub('\\', '/')):gsub("'", "''")
    local cmd
    if util.is_win() then
      -- fetch 成功才 reset；失败则写错误并退出
      cmd = vim.list_extend(util.pwsh(), {
        '-Command',
        table.concat({
          "$ErrorActionPreference = 'Stop'",
          "git -C '" .. q .. "' fetch origin",
          "if ($LASTEXITCODE -ne 0) { Write-Error 'git fetch 失败，已中止 reset'; exit 1 }",
          "git -C '" .. q .. "' reset --hard 'origin/" .. branch .. "'",
          'exit $LASTEXITCODE',
        }, '; '),
      })
    else
      cmd = {
        '/bin/bash',
        '-c',
        ("git -C '%s' fetch origin && git -C '%s' reset --hard 'origin/%s'"):format(q, q, branch),
      }
    end
    return {
      cmd = cmd,
      cwd = root,
      name = 'Git 强制重置',
      components = { 'default', 'reload_current_buffer' },
    }
  end,
}
