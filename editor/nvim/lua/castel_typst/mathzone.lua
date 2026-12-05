-- 基于 Neovim 内置 Tree-sitter 的 Typst 上下文判定（无废弃 ts_utils 依赖）
-- 精准区分：数学区、数学区内的双引号中文字符串、代码块、注释、普通中文正文
local M = {}

local MATH_NODES = {
  math = true,
  formula = true,
  equation = true,
}

local CODE_NODES = {
  raw_blck = true,
  raw_span = true,
  code = true,
}

local COMMENT_NODES = {
  comment = true,
  line_comment = true,
  block_comment = true,
}

local STRING_NODES = {
  string = true,
}

--- 获取光标前一位（Insert 模式下光标位于刚输入字符的右侧）对应的 Tree-sitter 节点
local function get_cursor_node()
  local ok, node = pcall(function()
    local row, col = unpack(vim.api.nvim_win_get_cursor(0))
    row = row - 1
    -- Insert 模式下向左侧偏移 1 字节，避免落在闭合 `$` 之外导致误判
    if vim.fn.mode():match("^i") and col > 0 then
      col = col - 1
    end
    return vim.treesitter.get_node({
      bufnr = 0,
      pos = { row, col },
      ignore_injections = false,
    })
  end)
  if ok then
    return node
  end
  return nil
end

--- 当未安装 tree-sitter-typst 时的轻量回退方案：按当前行光标前的非转义 `$` 奇偶性判断
local function fallback_in_mathzone()
  local line = vim.api.nvim_get_current_line()
  local col = vim.api.nvim_win_get_cursor(0)[2]
  local prefix = line:sub(1, col)
  local count = 0
  local i = 1
  while i <= #prefix do
    local ch = prefix:sub(i, i)
    if ch == "\\" then
      i = i + 2
    elseif ch == "$" then
      count = count + 1
      i = i + 1
    else
      i = i + 1
    end
  end
  return (count % 2) == 1
end

--- 判断光标是否位于 Typst 数学公式内（且不在公式的双引号中文字符串中）
function M.in_mathzone()
  local node = get_cursor_node()
  if not node then
    return fallback_in_mathzone()
  end

  while node do
    local t = node:type()
    -- 公式中写 `$ x "且" y $` 时，在双引号内应视为中文文本，不触发数学自动展开
    if STRING_NODES[t] then
      return false
    end
    if MATH_NODES[t] then
      return true
    end
    if CODE_NODES[t] or COMMENT_NODES[t] then
      return false
    end
    node = node:parent()
  end
  return false
end

--- 判断光标是否处于数学公式里的字符串节点（例如 `$ x "其中" y $`）
function M.in_math_string()
  local node = get_cursor_node()
  if not node then
    return false
  end
  local saw_string = false
  while node do
    local t = node:type()
    if STRING_NODES[t] then
      saw_string = true
    elseif MATH_NODES[t] then
      return saw_string
    end
    node = node:parent()
  end
  return false
end

function M.in_code()
  local node = get_cursor_node()
  while node do
    if CODE_NODES[node:type()] then
      return true
    end
    node = node:parent()
  end
  return false
end

function M.in_comment()
  local node = get_cursor_node()
  while node do
    if COMMENT_NODES[node:type()] then
      return true
    end
    node = node:parent()
  end
  return false
end

function M.in_text()
  return not M.in_mathzone() and not M.in_code() and not M.in_comment()
end

return M
