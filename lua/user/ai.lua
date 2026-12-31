-- AI：nickjvandyke/opencode.nvim
-- 桥接用：对话/审批/diff 都在 opencode TUI 里，nvim 只负责 mention、reload、quickfix
-- 前置：同一项目目录里有 opencode TUI 在跑（opencode v2+ / nvim 0.12+）
vim.pack.add({
  { src = 'https://github.com/nickjvandyke/opencode.nvim' },
})

vim.o.autoread = true -- reload 靠 autoread 生效
vim.g.opencode_opts = {
  reload = { enabled = true },
  quickfix = { enabled = true, open = 'first' },
}

-- -c = 续接当前目录（项目根）最近一次 session，没有才开新的
local opencode_cmd = 'opencode -c'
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

-- 选区/当前行发给 opencode，并把 TUI 顶出来直接打字（Zed 那套手感）
-- nvim 会把 <C-A-i> 规范化成 <M-C-I>，需要终端支持 kitty keyboard protocol，<M-i> 兜底
local function send_and_focus()
  local mode = vim.fn.mode()
  local from, to = vim.fn.line('.'), vim.fn.line('.')
  if mode == 'v' or mode == 'V' or mode == '\22' then
    from, to = vim.fn.line('v'), vim.fn.line('.')
    if from > to then
      from, to = to, from
    end
  end

  local path = vim.api.nvim_buf_get_name(0)
  if path == '' or vim.bo.buftype ~= '' then
    vim.notify('当前 buffer 不是文件', vim.log.levels.WARN, { title = 'opencode' })
    return
  end
  if vim.bo.modified then
    vim.notify('buffer 有未保存改动，mention 读的是磁盘版本（先 :w）', vim.log.levels.WARN, { title = 'opencode' })
  end

  -- 先把 TUI 顶出来（没有就拉一个），再把位置送进去。
  -- TUI 刚启动时 websocket 还没建好，mention 会直接报 "OpenCode is not connected"，
  -- 所以轮询 has_client()，连上再发，最多等 10 秒。
  local win = require('snacks.terminal').get(opencode_cmd, snacks_terminal_opts)
  if win then
    win:show():focus()
  else
    win = require('snacks.terminal').get(opencode_cmd, vim.tbl_extend('force', snacks_terminal_opts, { create = true }))
    if not win then
      vim.notify('opencode TUI 起不来，检查 `opencode` 是否在 PATH 里', vim.log.levels.ERROR, { title = 'opencode' })
      return
    end
    win:show():focus()
  end
  vim.cmd('startinsert')

  local tries = 0
  local function send()
    tries = tries + 1
    local ok, editor = pcall(require, 'opencode.editor')
    if ok and editor.has_client() then
      require('opencode').mention(path, from, to)
    elseif tries < 20 then
      vim.defer_fn(send, 500)
    else
      vim.notify('opencode 10 秒内没连上，稍后再按一次', vim.log.levels.WARN, { title = 'opencode' })
    end
  end
  send()
end

vim.keymap.set({ 'n', 'x' }, '<C-A-i>', send_and_focus, { desc = '把选区/当前行发给 OpenCode 并进 TUI' })
vim.keymap.set({ 'n', 'x' }, '<M-i>', send_and_focus, { desc = '把选区/当前行发给 OpenCode 并进 TUI（兜底）' })

-- quickfix 跳转：跳过去顺手把这一处 hunk 的 diff 弹出来
-- opencode 的改动都是工作区未提交内容，signify 的 hunk diff 对比 VCS 基线正好就是它；
-- 但 signify 的 diff 是异步算的，刚 :edit 进去时还拿不到 hunk，所以要等 updated_by 就绪
local function is_opencode_qf()
  local title = vim.fn.getqflist({ title = 0 }).title
  return type(title) == 'string' and title:sub(1, 8) == 'OpenCode'
end

local function show_hunk_diff(tries)
  tries = tries or 0
  local sy = vim.b.sy
  if type(sy) == 'table' and sy.updated_by ~= nil and sy.updated_by ~= '' then
    pcall(vim.cmd, 'SignifyHunkDiff')
  elseif tries < 20 then
    vim.defer_fn(function()
      show_hunk_diff(tries + 1)
    end, 100)
  else
    -- 等不到 signify 就再试一次，没有 hunk 时它自己会安静失败
    pcall(vim.cmd, 'SignifyHunkDiff')
  end
end

local function jump_and_diff(cmd)
  local ok, err = pcall(vim.cmd, cmd)
  if not ok then
    vim.notify(tostring(err), vim.log.levels.WARN, { title = 'opencode' })
    return
  end
  -- 在 quickfix 窗口里按 ]q/[q 时，`:cnext` 只挪列表光标、焦点仍留在 qf 窗口，
  -- 那里没有 b:sy，diff 永远等不到，所以先切回编辑窗口
  if vim.bo.buftype == 'quickfix' then
    pcall(vim.cmd, 'wincmd p')
  end
  if vim.bo.buftype == '' and is_opencode_qf() then
    show_hunk_diff()
  end
end

vim.keymap.set('n', '<leader>aq', '<cmd>copen<cr>', { desc = '打开 OpenCode 改动列表' })
vim.keymap.set('n', ']q', function()
  jump_and_diff('cnext')
end, { desc = '下一个改动 hunk（带 diff）' })
vim.keymap.set('n', '[q', function()
  jump_and_diff('cprev')
end, { desc = '上一个改动 hunk（带 diff）' })

-- quickfix 里回车同理：先走原生「跳到条目并进入文件窗口」，再看 diff
vim.api.nvim_create_autocmd('FileType', {
  pattern = 'qf',
  callback = function(args)
    if not is_opencode_qf() then
      return
    end
    vim.keymap.set('n', '<CR>', function()
      jump_and_diff('normal! \r')
    end, { buffer = args.buf, desc = '跳到 hunk 并看 diff' })
  end,
  desc = 'OpenCode 改动列表里回车直接看 diff',
})
