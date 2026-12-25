-- 破坏性操作的二次确认
-- 走 vim.ui.select：谁接管了 select（本机是 snacks 的 picker）就用谁的界面，风格和其它弹窗一致。
-- 语义：只有选中「继续」才执行，Esc / 关闭 / 选中任何信息行都算取消。

local M = {}

--- 组装 select 的候选项：取消排第一（默认光标落在最安全的地方），信息行放在后面
--- @param opts { details?: string[], confirm_label?: string, cancel_label?: string }
--- @return string[]
function M.build_items(opts)
  local items = {
    opts.cancel_label or '取消 —— 什么都不做',
    opts.confirm_label or '继续',
  }
  for _, line in ipairs(opts.details or {}) do
    items[#items + 1] = line
  end
  return items
end

--- 判断选择结果是否代表确认
--- @param items string[]
--- @param choice string|nil
--- @return boolean
function M.is_confirmed(items, choice)
  return choice ~= nil and choice == items[2]
end

--- 弹出确认
--- @param opts { title: string, details?: string[], win_title?: string, confirm_label?: string, cancel_label?: string, on_done: fun(confirmed: boolean) }
function M.ask(opts)
  local items = M.build_items(opts)
  local title = opts.win_title and (opts.win_title .. ' · ' .. opts.title) or opts.title

  vim.ui.select(items, {
    prompt = title,
    kind = 'confirm',
    format_item = function(item)
      return item
    end,
  }, function(choice)
    local confirmed = M.is_confirmed(items, choice)
    if opts.on_done then
      opts.on_done(confirmed)
    end
  end)
end

return M