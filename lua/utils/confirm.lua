-- 破坏性操作的二次确认：Neovim 原生 vim.fn.confirm 对话框
-- 按钮用 ASCII 字母 + & 加速键，渲染成 [Y]es / [C]ancel，敲一个字母即可（回车走默认的 Cancel）；
-- 中文按钮不能加 & —— 首字要过输入法、实际按不动，所以中文说明全部写在消息体里。
-- Esc / Ctrl-C 返回 0，一律当取消。

local M = {}

--- 弹出确认
--- @param opts { title: string, details?: string[], win_title?: string }
--- @param on_done fun(confirmed: boolean)
function M.ask(opts, on_done)
  local head = (opts.win_title and (opts.win_title .. ' · ') or '') .. opts.title

  local lines = { head, '' }
  for _, detail in ipairs(opts.details or {}) do
    lines[#lines + 1] = '  ' .. detail
  end
  local msg = table.concat(lines, '\n')

  local choice = vim.fn.confirm(msg, '&Yes\n&Cancel', 2, 'Warning')
  on_done(choice == 1)
end

return M
