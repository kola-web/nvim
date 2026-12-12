vim.pack.add({
  'https://github.com/Bekaboo/dropbar.nvim',
})

require('dropbar').setup({
  icons = {
    kinds = {
      symbols = require('mini.icons'),
    },
  },
  -- Neovim 0.13 移除了 BufModifiedSet 事件，dropbar 默认的 update_events 里还留着它，
  -- setup 时会直接抛 Invalid 'event'。换成等价的常规事件即可，winbar 不会漏更新。
  bar = {
    update_events = {
      win = { 'CursorMoved', 'WinResized' },
      buf = { 'FileChangedShellPost', 'TextChanged', 'ModeChanged', 'BufWritePost' },
      global = { 'DirChanged', 'VimResized' },
    },
  },
})

vim.keymap.set('n', '<leader>;', function()
  local dropbar_api = require('dropbar.api')
  dropbar_api.pick()
end, { desc = 'Pick symbols in winbar' })
