-- 静态页 / Markdown 实时预览：prelive.nvim（纯 lua + libuv，自带 HTTP 服务与热刷新）
-- 替换原来的 live-preview.nvim：后者在 Windows 上会走 Linux 专用的 fswatch 分支
-- 打印 "Error:  EPERM"，并在 filename 为 nil 时崩在 match_str。
-- prelive 的 watcher 本身处理了 nil filename / 监听失败回退轮询，不需要打补丁。

-- 插件已手工放置在 stdpath('data')/site/pack/core/opt/prelive.nvim（本机 git 连不上 GitHub）。
-- 若目录不存在（比如换到 mac），这里会尝试正常 clone；失败只提示，不打断启动。
local ok, err = pcall(vim.pack.add, { 'https://github.com/hat0uma/prelive.nvim' })
if not ok then
  vim.notify('prelive.nvim 未安装，<leader>xh 不可用：' .. tostring(err), vim.log.levels.ERROR)
  return
end

require('prelive').setup({
  server = { host = '127.0.0.1', port = 2255 },
})

vim.keymap.set('n', '<leader>xhg', '<cmd>PreLiveGo<cr>', { desc = 'Open buffer in live preview' })
vim.keymap.set('n', '<leader>xhs', '<cmd>PreLiveStatus<cr>', { desc = 'Live preview: served dirs' })
vim.keymap.set('n', '<leader>xhc', '<cmd>PreLiveCloseAll<cr>', { desc = 'Live preview: stop all' })
