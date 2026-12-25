-- AI：nickjvandyke/opencode.nvim
-- 桥接用：对话/审批/diff 都在 opencode TUI 里，nvim 只负责 mention、reload、quickfix
-- 前置：同一项目目录里有 opencode TUI 在跑（opencode v2+ / nvim 0.12+）
vim.pack.add({
  { src = 'https://github.com/nickjvandyke/opencode.nvim' },
})

vim.o.autoread = true -- reload 靠 autoread 生效
vim.g.opencode_opts = {
  reload = { enabled = true },
  quickfix = { enabled = false, open = 'first' },
}

local opencode_cmd = 'opencode'
---@type snacks.terminal.Opts
local snacks_terminal_opts = {
  win = {
    position = 'right',
    enter = false,
  },
}
-- TUI 开合（只绑 normal，t 模式里绑会吃掉在 opencode 输入框敲的字符）
vim.keymap.set({ 'n', 't' }, '<leader>ac', function()
  require('snacks.terminal').toggle(opencode_cmd, snacks_terminal_opts)
end, { desc = 'Toggle OpenCode' })

-- opencode 开始干活时把 TUI 顶出来
vim.api.nvim_create_autocmd('User', {
  pattern = { 'OpencodeEvent:session.execution.started' },
  callback = function()
    local win = require('snacks.terminal').get(opencode_cmd, { create = false })
    if win then
      win:show()
    end
  end,
})

-- mention：位置从磁盘读，未保存的 buffer 先 :w
vim.keymap.set({ 'n', 'x' }, '<leader>am', function()
  return require('opencode').operator()
end, { desc = '把 motion/选区提到 OpenCode', expr = true })

vim.keymap.set('n', '<leader>al', function()
  return require('opencode').operator() .. '_'
end, { desc = '把当前行提到 OpenCode', expr = true })

vim.keymap.set('n', '<leader>af', function()
  local path = vim.api.nvim_buf_get_name(0)
  if path ~= '' then
    require('opencode').mention(path)
  end
end, { desc = '把当前文件提到 OpenCode' })

-- quickfix 跳转
vim.keymap.set('n', '<leader>aq', '<cmd>copen<cr>', { desc = '打开 OpenCode 改动列表' })
vim.keymap.set('n', ']q', '<cmd>cnext<cr>', { desc = '下一个改动 hunk' })
vim.keymap.set('n', '[q', '<cmd>cprev<cr>', { desc = '上一个改动 hunk' })
