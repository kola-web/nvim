-- 逐 hunk 审阅 opencode 一轮的改动：像 Zed 的 review 一样，一处一处「保留 / 撤销」。
-- 数据来源：这一轮结束后从 opencode 服务端拿 session diff（unified patch），
-- 撤销某个 hunk = 把这一处 patch 反向应用（git apply -R），所以不依赖项目是不是 git 仓库。
local M = {}

---@class ai_review.Hunk
---@field header string 原始 @@ 头（含 @@ 后的函数上下文）
---@field body string[] hunk 正文（' ' / '+' / '-' / '\ ' 开头）
---@field lnum integer 改动在改动后文件里的起始行

---@class ai_review.File
---@field file string 相对项目根的路径（patch 里的路径）
---@field path string 绝对路径
---@field hunks ai_review.Hunk[]

---@type { root: string?, files: ai_review.File[] }
local state = { root = nil, files = {} }

---@param patch string
---@return ai_review.Hunk[]
local function parse_patch(patch)
  local hunks, current = {}, nil
  for line in (patch .. '\n'):gmatch('([^\n]*)\n') do
    if line:sub(1, 2) == '@@' then
      current = {
        header = line,
        body = {},
        lnum = tonumber(line:match('^@@ %-%d+,?%d* %+(%d+)')) or 1,
      }
      table.insert(hunks, current)
    elseif current then
      local marker = line:sub(1, 1)
      if marker == ' ' or marker == '+' or marker == '-' or line:sub(1, 1) == '\\' then
        table.insert(current.body, line)
      elseif line:sub(1, 1) ~= '' then
        -- 遇到 --- / +++ / diff --git 这类新文件头，当前 hunk 结束
        current = nil
      end
    end
  end
  return hunks
end

---记录一轮的改动，供 start() 逐个审阅
---@param root string 项目根（patch 里的路径相对它）
---@param diffs table[] opencode get_diff 返回的列表
---@return integer 可审阅的 hunk 总数
function M.set_turn(root, diffs)
  state.root = root
  state.files = {}
  local total = 0
  for _, diff in ipairs(diffs or {}) do
    if
      type(diff) == 'table'
      and type(diff.patch) == 'string'
      and diff.patch ~= ''
      and type(diff.file) == 'string'
      and diff.file ~= ''
      and diff.status ~= 'binary'
    then
      local hunks = parse_patch(diff.patch)
      if #hunks > 0 then
        state.files[#state.files + 1] = {
          file = diff.file,
          status = diff.status,
          path = vim.fs.joinpath(root, diff.file),
          hunks = hunks,
        }
        total = total + #hunks
      end
    end
  end
  return total
end

---把若干 hunk 反向应用（即撤销这些改动）
---@param file string patch 里的相对路径
---@param hunks ai_review.Hunk[]
---@return boolean ok, string? err
local function revert_hunks(file, hunks)
  if not state.root then
    return false, '没有记录项目根'
  end
  local lines = { '--- a/' .. file, '+++ b/' .. file }
  for _, hunk in ipairs(hunks) do
    table.insert(lines, hunk.header)
    vim.list_extend(lines, hunk.body)
  end

  local tmp = vim.fn.tempname() .. '.patch'
  vim.fn.writefile(lines, tmp)
  local ok, result = pcall(vim.system, {
    'git',
    'apply',
    '-R',
    '-p1',
    '--recount',
    '--unidiff-zero',
    '--whitespace=nowarn',
    tmp,
  }, { cwd = state.root, text = true })
  if not ok then
    pcall(os.remove, tmp)
    return false, tostring(result)
  end
  -- 必须等子进程读完 patch 再删临时文件，否则 git 会报 can't open patch
  local out = result:wait()
  pcall(os.remove, tmp)
  if out.code ~= 0 then
    return false, (out.stderr or out.stdout or ('git apply 退出码 ' .. tostring(out.code)))
  end
  return true
end

---在光标下方浮窗展示这个 hunk（ft=diff，自带增删配色）
---@param hunk ai_review.Hunk
---@return integer winid, integer bufnr
local function show_hunk(hunk)
  local text = { hunk.header }
  vim.list_extend(text, hunk.body)
  if #text > 24 then
    text = vim.list_slice(text, 1, 24)
    text[#text + 1] = '…（已截断，撤销仍按完整 hunk 执行）'
  end

  local buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, text)
  vim.bo[buf].filetype = 'diff'

  local width = 20
  for _, line in ipairs(text) do
    width = math.max(width, vim.fn.strdisplaywidth(line))
  end
  width = math.min(width + 2, math.max(vim.o.columns - 6, 20))

  local win = vim.api.nvim_open_win(buf, false, {
    relative = 'cursor',
    row = 1,
    col = 0,
    width = width,
    height = #text,
    style = 'minimal',
    border = 'rounded',
    title = ' hunk ',
  })
  return win, buf
end

---打开文件并跳到 hunk 位置
---@param entry ai_review.File
---@param hunk ai_review.Hunk
local function goto_hunk(entry, hunk)
  vim.cmd('silent! edit ' .. vim.fn.fnameescape(entry.path))
  local last = vim.api.nvim_buf_line_count(0)
  local row = math.max(1, math.min(hunk.lnum, last))
  pcall(vim.api.nvim_win_set_cursor, 0, { row, 0 })
  vim.cmd('normal! zz')
end

---这个 hunk 撤销后，同一文件里它下面的 hunk 行号要挪多少
---@param hunk ai_review.Hunk
local function hunk_delta(hunk)
  local added, removed = 0, 0
  for _, line in ipairs(hunk.body) do
    local c = line:sub(1, 1)
    if c == '+' then
      added = added + 1
    elseif c == '-' then
      removed = removed + 1
    end
  end
  return removed - added
end

---撤销一个 hunk，并处理「opencode 新建的文件被撤空」的情况
---@param entry ai_review.File
---@param hunk ai_review.Hunk
---@return boolean ok, string? err
local function revert_one(entry, hunk)
  local ok, err = revert_hunks(entry.file, { hunk })
  if not ok then
    return false, err
  end

  -- 新增文件反应用后只剩空文件：直接删掉，别留个空壳
  if entry.status == 'added' then
    local stat = vim.uv.fs_stat(entry.path)
    if stat and stat.size == 0 then
      pcall(os.remove, entry.path)
      local cur = vim.api.nvim_buf_get_name(0)
      if vim.fs.normalize(cur) == vim.fs.normalize(entry.path) then
        vim.cmd('silent! bdelete!')
        return true
      end
    end
  end

  vim.cmd('silent! edit!')
  return true
end

---从第 fi 个文件的第 hi 个 hunk 开始，把剩下的全部撤销
---@param files ai_review.File[]
---@param fi integer
---@param hi integer
---@return integer count, string[] errors
local function revert_rest(files, fi, hi)
  local count, errors = 0, {}
  -- 倒序处理，避免前面的改动影响后面 hunk 的行号上下文
  for i = #files, fi, -1 do
    local entry = files[i]
    local from = (i == fi) and hi or 1
    for h = #entry.hunks, from, -1 do
      local ok, err = revert_hunks(entry.file, { entry.hunks[h] })
      if ok then
        count = count + 1
      else
        errors[#errors + 1] = ('%s (%s)'):format(entry.file, tostring(err))
      end
    end
  end
  return count, errors
end

---逐 hunk 审阅上一轮改动
---@param opts? { choose?: fun(msg: string, choices: string, default: integer): integer }
function M.start(opts)
  opts = opts or {}
  local choose = opts.choose
    or function(msg, choices, default)
      return vim.fn.confirm(msg, choices, default, 'Question')
    end

  if not state.root or #state.files == 0 then
    vim.notify('还没有可审阅的改动（opencode 跑完一轮后才有）', vim.log.levels.INFO, { title = 'opencode' })
    return
  end

  local total = 0
  for _, entry in ipairs(state.files) do
    total = total + #entry.hunks
  end

  local kept, reverted, stopped = 0, 0, false
  local seen = 0

  for fi, entry in ipairs(state.files) do
    if stopped then
      break
    end
    for hi, hunk in ipairs(entry.hunks) do
      if stopped then
        break
      end
      seen = seen + 1
      goto_hunk(entry, hunk)
      local win, buf = show_hunk(hunk)

      local choice = choose(
        ('%s\n第 %d/%d 处，共 %d 个文件'):format(entry.file, seen, total, #state.files),
        '&保留\n&撤销这处\n撤销&其余全部\n&跳过这处',
        1
      )

      pcall(vim.api.nvim_win_close, win, true)
      pcall(vim.api.nvim_buf_delete, buf, { force = true })

      if choice == 1 then
        kept = kept + 1
      elseif choice == 2 then
        local ok, err = revert_one(entry, hunk)
        if ok then
          reverted = reverted + 1
          -- 前面的 hunk 被撤销后行号会挪，后面的 hunk 跟着校正，避免跳到错位置
          local delta = hunk_delta(hunk)
          if delta ~= 0 then
            for k = hi + 1, #entry.hunks do
              entry.hunks[k].lnum = math.max(1, entry.hunks[k].lnum + delta)
            end
          end
        else
          vim.notify('撤销失败：' .. tostring(err), vim.log.levels.ERROR, { title = 'opencode' })
        end
      elseif choice == 3 then
        local count, errors = revert_rest(state.files, fi, hi)
        reverted = reverted + count
        vim.cmd('silent! edit!')
        if #errors > 0 then
          vim.notify(
            '有 ' .. #errors .. ' 处撤销失败：\n' .. table.concat(errors, '\n'),
            vim.log.levels.ERROR,
            { title = 'opencode' }
          )
        end
        stopped = true
      elseif choice == 4 then
        -- 跳过这处，接着看同一个文件后面的 hunk
      else
        -- ESC / 关闭：整轮停下来，已处理的结果保留
        stopped = true
      end
    end
  end

  vim.cmd('silent! checktime')
  vim.notify(
    ('审阅结束：保留 %d 处，撤销 %d 处'):format(kept, reverted),
    vim.log.levels.INFO,
    { title = 'opencode' }
  )
end

return M
