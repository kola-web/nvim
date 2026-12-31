local utils = require('utils')

-- Shorten function name

local keymap = vim.keymap.set
-- Silent keymap option
local opts = { silent = true, noremap = true }

--Remap space as leader key
keymap('', '<Space>', '<Nop>', opts)

-- Modes
--   normal_mode = "n",
--   insert_mode = "i",
--   visual_mode = "v",
--   visual_block_mode = "x",
--   term_mode = "t",
--   command_mode = "c",

keymap('i', '<C-e>', '<End>', opts)
keymap('i', '<C-a>', '<Home>', opts)

-- better up/down
keymap({ 'n', 'x' }, 'j', "v:count == 0 ? 'gj' : 'j'", { desc = 'Down', expr = true, silent = true })
keymap({ 'n', 'x' }, '<Down>', "v:count == 0 ? 'gj' : 'j'", { desc = 'Down', expr = true, silent = true })
keymap({ 'n', 'x' }, 'k', "v:count == 0 ? 'gk' : 'k'", { desc = 'Up', expr = true, silent = true })
keymap({ 'n', 'x' }, '<Up>', "v:count == 0 ? 'gk' : 'k'", { desc = 'Up', expr = true, silent = true })

-- 窗口移动/缩放：基础降级层（smart-splits 正常时后加载覆盖为增强版；
-- 插件缺失/出错时这些基础映射兜底可用）
keymap('n', '<C-h>', '<C-w>h', { desc = 'Go to Left Window', remap = true })
keymap('n', '<C-j>', '<C-w>j', { desc = 'Go to Lower Window', remap = true })
keymap('n', '<C-k>', '<C-w>k', { desc = 'Go to Upper Window', remap = true })
keymap('n', '<C-l>', '<C-w>l', { desc = 'Go to Right Window', remap = true })
keymap('n', '<C-Up>', '<cmd>resize +2<cr>', { desc = 'Increase Window Height' })
keymap('n', '<C-Down>', '<cmd>resize -2<cr>', { desc = 'Decrease Window Height' })
keymap('n', '<C-Left>', '<cmd>vertical resize -2<cr>', { desc = 'Decrease Window Width' })
keymap('n', '<C-Right>', '<cmd>vertical resize +2<cr>', { desc = 'Increase Window Width' })

-- fold
keymap('n', 'z1', '<cmd>set foldlevel=1<cr>', { desc = 'Fold level 1' })
keymap('n', 'z2', '<cmd>set foldlevel=2<cr>', { desc = 'Fold level 2' })
keymap('n', 'z3', '<cmd>set foldlevel=3<cr>', { desc = 'Fold level 3' })
keymap('n', 'z4', '<cmd>set foldlevel=4<cr>', { desc = 'Fold level 4' })
keymap('n', 'z5', '<cmd>set foldlevel=5<cr>', { desc = 'Fold level 5' })
keymap('n', 'z6', '<cmd>set foldlevel=6<cr>', { desc = 'Fold level 6' })
keymap('n', 'z7', '<cmd>set foldlevel=7<cr>', { desc = 'Fold level 7' })
keymap('n', 'z8', '<cmd>set foldlevel=8<cr>', { desc = 'Fold level 8' })
keymap('n', 'z9', '<cmd>set foldlevel=9<cr>', { desc = 'Fold level 9' })
keymap('n', 'z0', '<cmd>set foldlevel=99<cr>', { desc = 'Fold level 99' })

-- All
keymap('', '<S-l>', '$', opts)
keymap('', '<S-h>', '^', opts)

keymap('n', 'BB', '<cmd>enew<cr>', opts)
-- keymap('n', 'BS', '<cmd>enew<cr><cmd>set filetype=json<cr>', opts)
-- keymap('n', 'BJ', '<cmd>enew<cr><cmd>set filetype=javascript<cr>', opts)
-- keymap('n', 'BT', '<cmd>enew<cr><cmd>set filetype=typescript<cr>', opts)
-- keymap('n', 'BV', '<cmd>enew<cr><cmd>set filetype=vue<cr>', opts)
-- keymap('n', 'BH', '<cmd>enew<cr><cmd>set filetype=html<cr>', opts)
-- keymap('n', 'BL', '<cmd>enew<cr><cmd>set filetype=lua<cr>', opts)

-- stylua: ignore start
keymap('n', 'BC', function() utils.scratch_open(vim.bo.filetype) end, opts)
keymap('n', 'BS', function() utils.scratch_open('json') end, opts)
keymap('n', 'BJ', function() utils.scratch_open('javascript') end, opts)
keymap('n', 'BT', function() utils.scratch_open('typescript') end, opts)
keymap('n', 'BV', function() utils.scratch_open('vue') end, opts)
keymap('n', 'BH', function() utils.scratch_open('html') end, opts)
keymap('n', 'BL', function() utils.scratch_open('lua') end, opts)
keymap('n', 'BP', function() utils.scratch_open('python') end, opts)
-- stylua: ignore end

-- vue jump
keymap('n', ']s', '/<script<cr>', opts)
keymap('n', ']c', '/<style<cr>', opts)

-- Navigate buffers：基础降级层（bufferline.nvim 正常时后加载覆盖为增强版）
keymap('n', '<tab>', '<Cmd>bnext<CR>', opts)
keymap('n', '<S-tab>', '<Cmd>bprevious<CR>', opts)

-- add space line
keymap('n', ']<space>', "<Cmd>put =repeat(nr2char(10), v:count1) <Bar> '[-1<CR>", opts)
keymap('n', '[<space>', "<Cmd>put! =repeat(nr2char(10), v:count1) <Bar> ']+1<CR>", opts)

-- Better paste
keymap('v', 'p', '"_dP', opts)

-- Visual --
-- Stay in indent mode
keymap('v', '<', '<gv', opts)
keymap('v', '>', '>gv', opts)

keymap('n', '<leader>h', '<Cmd>nohlsearch<Bar>diffupdate<Bar>normal! <C-L><CR>', { desc = 'Redraw / clear hlsearch / diff update' })

-- replace & complie
keymap('n', '<leader>xS', function()
  require('overseer').run_task({ name = 'compile scss' })
end, { desc = 'Compile current scss' })
keymap('n', '<leader>xps', function()
  require('overseer').run_task({ name = 'watch scss' })
end, { desc = 'Watch scss' })
keymap('n', '<leader>rd', '<cmd>%s/<div/<view/g<cr><cmd>%s/<\\/div/<\\/view/g<cr>', { desc = 'div -> view' })
keymap('n', '<leader>rv', '<cmd>%s/<view/<div/g<cr><cmd>%s/<\\/view/<\\/div/g<cr>', { desc = 'view -> div' })
keymap('n', '<leader>rp', '<cmd>%s#\\(\\d\\+\\)px#\\=printf("%d",submatch(1))."rpx"#g<cr>', { desc = 'px -> rpx' })
keymap('n', '<leader>rP', '<cmd>%s#\\(\\d\\+\\)rpx#\\=printf("%d",submatch(1))."px"#g<cr>', { desc = 'rpx -> px' })
keymap('n', '<leader>ro', '<cmd>%s#\\(\\d\\+\\)rpx#\\=printf("%d",submatch(1) / 2)."px"#g<cr>', { desc = 'rpx/2 -> px' })
keymap('n', '<leader>re', '<cmd>%s#\\(\\d\\+\\)px#\\=printf("%f",submatch(1) / 100.0)."rem"#g<cr>', { desc = 'px -> rem' })
keymap('n', '<leader>rl', '<cmd>%s#\\(\\d\\+\\)px#\\=printf("%.2f",submatch(1) / 1080.0 * 750)."px"#g<cr>', { desc = '1080px -> 750px' })
keymap('n', '<leader>rr', require('utils.quickType').generate_type, { desc = 'quicktype' })
keymap('n', '<leader>rt', require('utils.swap_ternary').swap_ternary, { desc = 'Swap ternary' })
keymap('n', '<leader>rx', require('utils').wrap_book_bracket_to_text_tag, {
  desc = '将光标所在《xxx》替换为 <text>xxx</text>',
})

keymap('n', '<leader>vv', function()
  utils.compare_to_clipboard()
end, { desc = 'diff clip' })

-- fzf-lua
keymap('t', '<esc>', [[<C-\><C-n>]])

-- https://github.com/mhinz/vim-galore#saner-behavior-of-n-and-n
keymap('n', 'n', "'Nn'[v:searchforward].'zv'", { expr = true, desc = 'Next search result' })
keymap('x', 'n', "'Nn'[v:searchforward]", { expr = true, desc = 'Next search result' })
keymap('o', 'n', "'Nn'[v:searchforward]", { expr = true, desc = 'Next search result' })
keymap('n', 'N', "'nN'[v:searchforward].'zv'", { expr = true, desc = 'Prev search result' })
keymap('x', 'N', "'nN'[v:searchforward]", { expr = true, desc = 'Prev search result' })
keymap('o', 'N', "'nN'[v:searchforward]", { expr = true, desc = 'Prev search result' })

-- Add undo break-points
keymap('i', ',', ',<c-g>u')
keymap('i', '.', '.<c-g>u')
keymap('i', ';', ';<c-g>u')
keymap('i', ':', ':<c-g>u')

keymap('n', '<leader><tab>l', '<cmd>tablast<cr>', { desc = 'Last Tab' })
keymap('n', '<leader><tab>f', '<cmd>tabfirst<cr>', { desc = 'First Tab' })
keymap('n', '<leader><tab><tab>', '<cmd>tabnew<cr>', { desc = 'New Tab' })
keymap('n', '<leader><tab>n', '<cmd>tabnext<cr>', { desc = 'Next Tab' })
keymap('n', '<leader><tab>c', '<cmd>tabclose<cr>', { desc = 'Close Tab' })
keymap('n', '<leader><tab>p', '<cmd>tabprevious<cr>', { desc = 'Previous Tab' })

-- save file
keymap('n', '<leader>w', '<Cmd>silent! update | redraw<CR>', { desc = 'save file' })

-- vim.keymap.set("n", "<leader>bo", "<cmd>%bd|e#<cr>", {desc="Close all buffers but the current one"}) -- https://stackoverflow.com/a/42071865/516188

-- terminal mappings
-- <C-\> 统一交给 snacks（lua/user/snacks.lua 里绑，终端里也是 hide 而不是 close，
-- 保住终端里的 opencode/overseer 会话），这里不再重复绑，免得谁后加载谁生效

-- 按下 <leader>oz 用 Zed 打开当前项目
keymap('n', '<leader>oz', function()
  local cwd = vim.fn.getcwd()
  local cmd = { 'zed', cwd }
  vim.fn.jobstart(cmd, { detach = true })
end, { desc = 'Open current project in Zed' })

-- 按下 <leader>oo 用当前目录打开（或切换）opencode 桌面端项目
-- 桌面端是单实例，用官方 deep link 把目录传给它：
-- opencode://open-project?directory=<urlencoded cwd>
-- 第一次会弹出目录确认框（防恶意链接），确认后即打开该项目
keymap('n', '<leader>oo', function()
  local exe = vim.fs.joinpath(vim.env.LOCALAPPDATA or '', 'Programs', 'ai.opencode.desktop', 'opencode-desktop.exe')
  if vim.fn.executable(exe) ~= 1 then
    vim.notify('找不到 opencode 桌面端：' .. exe, vim.log.levels.ERROR)
    return
  end
  -- vim.uri_encode 不编码 '+'，而桌面端把 query 里的 '+' 当空格，需单独编码
  local dir = vim.uri_encode(vim.fn.getcwd(), true):gsub('%+', '%%2B')
  local url = 'opencode://open-project?directory=' .. dir
  vim.fn.jobstart({ exe, url }, { detach = true })
end, { desc = 'Open current project in OpenCode Desktop' })

-- open in VSCode
keymap('n', '<leader>oc', function()
  local file = vim.api.nvim_buf_get_name(0)
  local cwd = vim.fn.getcwd()
  local line = vim.api.nvim_win_get_cursor(0)[1]
  local cmd = { 'code', cwd, '--goto', file .. ':' .. line }
  vim.fn.jobstart(cmd, { detach = true })
end, { desc = 'Open current file & project in VSCode, keep cursor line' })

-- open in trae
keymap('n', '<leader>ot', function()
  local file = vim.api.nvim_buf_get_name(0)
  local cwd = vim.fn.getcwd()
  local line = vim.api.nvim_win_get_cursor(0)[1]
  local cmd = { 'trae', cwd, '--goto', file .. ':' .. line }
  vim.fn.jobstart(cmd, { detach = true })
end, { desc = 'Open current file & project in VSCode, keep cursor line' })

-- open file explorer, compatible Windows / Mac / Linux
keymap('n', '<leader>oe', function()
  local filepath = vim.api.nvim_buf_get_name(0)
  if filepath == nil or filepath == '' then
    vim.notify('无文件buffer', vim.log.levels.WARN)
    return
  end

  -- ✨直接取nvim启动打开的文件夹 cwd
  local root_dir = vim.fn.getcwd()

  -- 跨平台打开资源管理器
  if vim.fn.has('win32') == 1 then
    vim.fn.system(string.format([[cmd /c start "" "%s"]], root_dir))
  elseif vim.fn.has('mac') == 1 then
    vim.fn.system({ 'open', root_dir })
  else
    vim.fn.system({ 'xdg-open', root_dir })
  end
end, { desc = 'Open folder in file explorer' })

-- SVN 强制覆盖 / Git 强制重置（overseer 任务实现，成功后自动刷新当前 buffer）
keymap('n', '<leader>us', function()
  local tpl = require('overseer.template.user.svn_force_update')
  local h = tpl.helpers

  -- 用 buffer 名判断：空 buffer 时 expand('%:p:h') 会回落成 cwd，容易误 update 整个目录
  local bufname = vim.api.nvim_buf_get_name(0)
  if bufname == '' then
    vim.notify('SVN 强制覆盖：当前 buffer 没有对应文件，无法定位目录', vim.log.levels.WARN)
    return
  end
  local dir = vim.fn.fnamemodify(bufname, ':h')

  local root = h.wc_root(dir)
  local rev = h.revision(dir)
  local url = h.url(dir)

  local details = {
    '目录  ' .. vim.fn.fnamemodify(dir, ':~'),
  }
  if url then
    details[#details + 1] = '远端  ' .. url .. (rev and ('  (r' .. rev .. ')') or '')
  elseif rev then
    details[#details + 1] = '版本  r' .. rev
  end
  -- 当前文件在子目录时，说明作用范围只到该子目录
  if root and vim.fs.normalize(root) ~= vim.fs.normalize(dir) then
    details[#details + 1] = '范围  只这个子目录，工作副本是 ' .. vim.fn.fnamemodify(root, ':~')
  end
  details[#details + 1] = '命令  svn revert -R  +  svn update'

  require('utils.confirm').ask({
    win_title = 'SVN 强制覆盖',
    title = '本地修改会全部丢弃',
    details = details,
  }, function(confirmed)
    if not confirmed then
      vim.notify('SVN 强制覆盖已取消', vim.log.levels.INFO)
      return
    end
    require('overseer').run_task({ name = 'SVN 强制覆盖' })
  end)
end, { desc = 'SVN 丢弃本地更改并更新到远端（revert -R + update）', noremap = true, silent = false })

keymap('n', '<leader>ug', function()
  local tpl = require('overseer.template.user.git_force_reset')
  local h = tpl.helpers

  local filepath = vim.api.nvim_buf_get_name(0)
  if filepath == '' then
    vim.notify('Git 强制重置：当前 buffer 没有对应文件，无法定位仓库', vim.log.levels.WARN)
    return
  end
  local root = h.find_git_root(vim.fn.fnamemodify(filepath, ':h'))
  if not root then
    vim.notify('Git 强制重置：向上未找到 .git，已中止', vim.log.levels.WARN)
    return
  end
  local branch = h.current_branch(root)
  if not branch then
    vim.notify('Git 强制重置：处于 detached HEAD 或取不到分支，已中止', vim.log.levels.WARN)
    return
  end

  local details = {
    '目标仓库',
    '  ' .. vim.fn.fnamemodify(root, ':~'),
    '执行',
    '  git fetch origin  +  reset --hard origin/' .. branch,
  }

  require('utils.confirm').ask({
    win_title = 'Git 强制重置',
    title = '本地提交与未提交修改都会丢失',
    details = details,
  }, function(confirmed)
    if not confirmed then
      vim.notify('Git 强制重置已取消', vim.log.levels.INFO)
      return
    end
    require('overseer').run_task({ name = 'Git 强制重置' })
  end)
end, { desc = 'Git 强制重置到远端（fetch + reset --hard，丢弃本地更改）', noremap = true, silent = false })

vim.keymap.set({ 'n', 'x' }, '<leader>uq', function()
  local mc_ns = vim.api.nvim_create_namespace('nvim.multicursor')
  vim.api.nvim_buf_clear_namespace(0, mc_ns, 0, -1)
end, { desc = '清除多光标' })

