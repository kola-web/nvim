vim.pack.add({
  'https://github.com/neovim/nvim-lspconfig',
  'https://github.com/folke/neoconf.nvim',
  'https://github.com/b0o/schemastore.nvim',
})

local icons = require('utils.icons')
local utils = require('utils.init')

require('neoconf').setup()

vim.diagnostic.config({
  update_in_insert = false,
  severity_sort = true,
  float = { border = 'rounded', source = 'if_many' },
  underline = { severity = { min = vim.diagnostic.severity.WARN } },
  signs = {
    text = {
      [vim.diagnostic.severity.ERROR] = icons.diagnostics.Error,
      [vim.diagnostic.severity.WARN] = icons.diagnostics.Warn,
      [vim.diagnostic.severity.HINT] = icons.diagnostics.Hint,
      [vim.diagnostic.severity.INFO] = icons.diagnostics.Info,
    },
  },
  -- 只在当前光标行的行尾显示诊断（virtual_lines 关闭，不再占用整行）
  virtual_text = {
    source = 'if_many',
    spacing = 2,
    current_line = true,
  },
  virtual_lines = false,
  jump = {
    on_jump = function(_, bufnr)
      vim.diagnostic.open_float({
        bufnr = bufnr,
        scope = 'cursor',
        focus = false,
      })
    end,
  },
})

local diagnostic_goto = function(next, severity)
  return function()
    vim.diagnostic.jump({
      count = (next and 1 or -1) * vim.v.count1,
      severity = severity and vim.diagnostic.severity[severity] or nil,
    })
  end
end

local function on_lsp_attach(args)
  local buffer = args.buf
  local client = vim.lsp.get_client_by_id(args.data.client_id)
  local keymap = vim.keymap.set

  -- .vue 的语义高亮交给 vue_ls，按 buffer 关掉 ts_ls 的，避免两套 token 叠加。
  -- 用 semantic_tokens.enable(false, {bufnr, client_id}) 而不是改 client.server_capabilities，
  -- 因为同一个 ts_ls client 也会服务同项目的 .ts/.tsx buffer，改能力会波及它们。
  if client.name == 'ts_ls' and vim.bo[buffer].filetype == 'vue' then
    vim.lsp.semantic_tokens.enable(false, { bufnr = buffer, client_id = client.id })
  end

  if client.name == 'vue_ls' then
    if client.server_capabilities and client.server_capabilities.semanticTokensProvider then
      client.server_capabilities.semanticTokensProvider.full = false
    end
  end

  if client.name == 'vuels' then
    if client.server_capabilities then
      client.server_capabilities.documentHighlightProvider = false
    end
  end

  keymap('n', 'gl', vim.diagnostic.open_float, { desc = 'Float diagnostic', buf = buffer })
  -- K(hover) 由 nvim 0.12 内建默认映射提供，无需重复定义
  keymap('n', '<leader>la', vim.lsp.buf.code_action, { desc = 'Code action', buf = buffer })
  keymap('n', '<leader>li', function()
    local enabled = vim.lsp.inlay_hint.is_enabled({ bufnr = buffer })
    vim.lsp.inlay_hint.enable(not enabled, { bufnr = buffer })
  end, { desc = 'Toggle Inlay Hints', buf = buffer })
  keymap('n', '<leader>lH', vim.lsp.buf.signature_help, { desc = 'Signature Help', buf = buffer })
  keymap('n', '<leader>lq', function()
    vim.diagnostic.setqflist()
  end, { desc = 'Diagnostics to Quickfix', buf = buffer })
  keymap('n', '<leader>lc', vim.lsp.codelens.run, { desc = 'Run Codelens', buf = buffer })
  keymap('n', '<leader>lR', function()
    Snacks.rename.rename_file()
  end, { desc = 'Rename file', buf = buffer })
  keymap('n', '<leader>lr', vim.lsp.buf.rename, { desc = 'Rename', buf = buffer })
  keymap('n', '<leader>ld', '<cmd>lua vim.diagnostic.setloclist()<CR>', { desc = 'diagnostic', buf = buffer })
  keymap('n', '<leader>le', function()
    vim.lsp.buf.code_action({
      apply = true,
      context = { only = { 'source.fixAll.eslint' }, diagnostics = {} },
    })
  end, { desc = 'Eslint FixAll', buf = buffer })
  keymap('n', '<leader>lo', function()
    vim.lsp.buf.code_action({ apply = true, context = { only = { 'source.organizeImports' } } })
  end, { desc = 'Organize Imports', buf = buffer })
  keymap('n', ']]', function()
    Snacks.words.jump(vim.v.count1)
  end, { desc = 'Next Reference', buf = buffer })
  keymap('n', '[[', function()
    Snacks.words.jump(-vim.v.count1)
  end, { desc = 'Prev Reference', buf = buffer })

  keymap('n', ']d', diagnostic_goto(true), { desc = 'Next Diagnostic', buf = buffer })
  keymap('n', '[d', diagnostic_goto(false), { desc = 'Prev Diagnostic', buf = buffer })
  keymap('n', ']e', diagnostic_goto(true, 'ERROR'), { desc = 'Next Error', buf = buffer })
  keymap('n', '[e', diagnostic_goto(false, 'ERROR'), { desc = 'Prev Error', buf = buffer })
  keymap('n', ']w', diagnostic_goto(true, 'WARN'), { desc = 'Next Warning', buf = buffer })
  keymap('n', '[w', diagnostic_goto(false, 'WARN'), { desc = 'Prev Warning', buf = buffer })
end

vim.api.nvim_create_autocmd('LspAttach', {
  group = vim.api.nvim_create_augroup('kola-lsp-attach', { clear = true }),
  callback = on_lsp_attach,
})

local has_blink, blink = pcall(require, 'blink.cmp')
-- blink 的 capabilities 已基于 vim.lsp.protocol.make_client_capabilities() 计算，无需再手动合并
local capabilities = vim.tbl_deep_extend('force', {
  textDocument = {
    foldingRange = {
      dynamicRegistration = false,
      lineFoldingOnly = true,
    },
  },
}, has_blink and blink.get_lsp_capabilities() or {})

vim.lsp.config('*', {
  capabilities = vim.deepcopy(capabilities),
  root_markers = { '.git' },
})

local emmet_language_server = require('neoconf').get('emmet_language_server') or {}
vim.lsp.config('emmet_language_server', emmet_language_server)

local servers = utils.servers

-- vue_ls / vuels / ts_ls 是否挂载改由各 server 的 root_dir 按 buffer 所属项目决定，
-- 不再根据启动时的 cwd 做全局开关。
for _, server in pairs(servers) do
  vim.lsp.enable(server)
end

vim.keymap.set('n', '<leader>ln', '<cmd>Neoconf<cr>', { desc = 'Neoconf' })
vim.keymap.set('n', '<leader>L', '<cmd>LspRestart<cr>', { desc = 'lspRestart' })
