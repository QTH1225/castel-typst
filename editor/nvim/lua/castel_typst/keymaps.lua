-- castel_typst 中文友好快捷键与拼写配置
local ime = require("castel_typst.ime")
local lsp = require("castel_typst.lsp")
local mathzone = require("castel_typst.mathzone")

local M = {}

local function expand_incfig_snippet(rel_path, default_caption, slug)
  local ok_ls, ls = pcall(require, "luasnip")
  if ok_ls then
    local s = ls.snippet
    local t = ls.text_node
    local i = ls.insert_node
    ls.snip_expand(s("", {
      t('#incfig(image("'),
      t(rel_path),
      t('", width: '),
      i(2, "78%"),
      t("), caption: ["),
      i(1, default_caption),
      t("]) <fig:"),
      t(slug),
      t({ ">", "" }),
      i(0),
    }))
    return
  end
  local line = string.format('#incfig(image("%s", width: 78%%), caption: [%s]) <fig:%s>', rel_path, default_caption, slug)
  vim.api.nvim_put({ line }, "l", true, true)
end

local function insert_figure(scripts_dir)
  vim.ui.input({ prompt = "插图名称（英文短名，如 cauchy-seq）: " }, function(name)
    if not name or vim.trim(name) == "" then
      return
    end
    name = vim.trim(name)
    local source_file = vim.fn.expand("%:p")
    local helper = scripts_dir and (scripts_dir .. "/fig_helper.py") or nil

    if helper and vim.fn.filereadable(helper) == 1 then
      local out = vim.fn.system({
        "python",
        helper,
        "create",
        name,
        "--source-file",
        source_file,
        "--open",
        "--snippet-only",
      })
      if vim.v.shell_error == 0 and vim.trim(out) ~= "" then
        local rel, slug = vim.trim(out):match('image%("([^"]+)".*<fig:([^>]+)>')
        if rel and slug then
          expand_incfig_snippet(rel, name, slug)
          return
        end
        vim.api.nvim_put({ vim.trim(out) }, "l", true, true)
        return
      end
    end

    expand_incfig_snippet("../figures/" .. name .. ".svg", name, name)
  end)
end

local function paste_clipboard_figure(scripts_dir)
  local helper = scripts_dir and (scripts_dir .. "/fig_helper.py") or nil
  if not helper or vim.fn.filereadable(helper) ~= 1 then
    vim.notify("未找到 fig_helper.py，请检查 scripts_dir 配置", vim.log.levels.ERROR)
    return
  end
  local source_file = vim.fn.expand("%:p")
  local out = vim.fn.system({
    "python",
    helper,
    "paste",
    "--source-file",
    source_file,
    "--snippet-only",
  })
  if vim.v.shell_error ~= 0 then
    vim.notify(vim.trim(out), vim.log.levels.WARN)
    return
  end
  local line = vim.trim(out)
  if line ~= "" then
    local rel, slug = line:match('image%("([^"]+)".*<fig:([^>]+)>')
    if rel and slug then
      expand_incfig_snippet(rel, "图题", slug)
    else
      vim.api.nvim_put({ line }, "l", true, true)
    end
    vim.notify("已保存剪贴板图片（直接输入图题，按 Tab 调宽度/换行）", vim.log.levels.INFO)
  end
end

local function find_repo_root(buf_path)
  local dir = vim.fs.dirname(buf_path)
  local tpl = vim.fs.find("templates", { path = dir, upward = true, type = "directory" })
  if tpl and #tpl > 0 then
    return vim.fs.dirname(tpl[1])
  end
  return dir
end

local function find_course_dir(buf_path)
  local dir = vim.fs.dirname(buf_path)
  local master = vim.fs.find("master.typ", { path = dir, upward = true, type = "file" })
  if master and #master > 0 then
    return vim.fs.dirname(master[1])
  end
  return nil
end

local function compile_typst_pdf(final_mode)
  local buf_path = vim.fn.expand("%:p")
  if buf_path == "" then
    return
  end
  vim.cmd("silent write")
  local root = find_repo_root(buf_path)
  local course_dir = find_course_dir(buf_path)
  local entry = course_dir and (course_dir .. "/master.typ") or buf_path
  local suffix = final_mode and "-final.pdf" or ".pdf"
  local out_pdf = entry:gsub("%.typ$", suffix)

  local cmd = { "typst", "compile", "--root", root }
  if final_mode then
    table.insert(cmd, "--input")
    table.insert(cmd, "draft=false")
  end
  table.insert(cmd, entry)
  table.insert(cmd, out_pdf)

  vim.notify("正在编译 Typst PDF: " .. vim.fn.fnamemodify(out_pdf, ":t") .. " ...", vim.log.levels.INFO)
  vim.system(cmd, { text = true }, function(res)
    vim.schedule(function()
      if res.code == 0 then
        vim.notify("编译成功 -> " .. out_pdf, vim.log.levels.INFO)
      else
        vim.notify("Typst 编译失败:\n" .. (res.stderr or res.stdout or ""), vim.log.levels.ERROR)
      end
    end)
  end)
end

local function open_review_picker(scripts_dir)
  local cli = scripts_dir and (scripts_dir .. "/castel_notes.py") or nil
  if not cli or vim.fn.filereadable(cli) ~= 1 then
    vim.notify("未找到 castel_notes.py", vim.log.levels.ERROR)
    return
  end
  local buf_path = vim.fn.expand("%:p")
  local target = find_course_dir(buf_path) or buf_path
  local out = vim.fn.system({ "python", cli, "review", target, "--json" })
  if vim.v.shell_error ~= 0 then
    vim.notify("扫描待补清单失败:\n" .. vim.trim(out), vim.log.levels.ERROR)
    return
  end
  local ok, data = pcall(vim.json.decode, out)
  if not ok or type(data) ~= "table" then
    vim.notify("解析待补清单 JSON 失败", vim.log.levels.ERROR)
    return
  end

  local entries = {}
  for _, it in ipairs(data.doubts or {}) do
    table.insert(entries, {
      display = string.format("[存疑] %s:%d %s%s", it.file, it.line, it.topic ~= "" and ("(" .. it.topic .. ") ") or "", it.summary or ""),
      path = it.path,
      line = it.line,
    })
  end
  for _, it in ipairs(data.proof_todos or {}) do
    table.insert(entries, {
      display = string.format("[证明待补] %s:%d %s%s", it.file, it.line, it.topic ~= "" and ("(" .. it.topic .. ") ") or "", it.summary or ""),
      path = it.path,
      line = it.line,
    })
  end
  for _, ex in ipairs(data.unsolved_exercises or {}) do
    table.insert(entries, {
      display = string.format("[未解习题 <%s>] %s:%d %s", ex.label, ex.file, ex.line, ex.title or ex.summary or ""),
      path = ex.path,
      line = ex.line,
    })
  end

  if #entries == 0 then
    vim.notify("本课程当前暂无未处理的课堂存疑、待补证明或未解习题。", vim.log.levels.INFO)
    return
  end

  vim.ui.select(entries, {
    prompt = string.format("课后待补清单（共 %d 项，回车直达）：", #entries),
    format_item = function(item)
      return item.display
    end,
  }, function(choice)
    if not choice then
      return
    end
    vim.cmd.edit(vim.fn.fnameescape(choice.path))
    pcall(vim.api.nvim_win_set_cursor, 0, { choice.line, 0 })
    vim.cmd("normal! zz")
  end)
end

function M.setup(opts)
  local group = vim.api.nvim_create_augroup("CastelTypstKeymaps", { clear = true })

  vim.api.nvim_create_autocmd("FileType", {
    group = group,
    pattern = "typst",
    callback = function(ev)
      local bufnr = ev.buf
      local map = function(mode, lhs, rhs, desc)
        vim.keymap.set(mode, lhs, rhs, { buffer = bufnr, silent = true, desc = desc })
      end

      -- 关键中文优化：英文术语继续享受 Castel 盲打拼写纠错，CJK 汉字不标红
      vim.opt_local.spell = true
      vim.opt_local.spelllang = { "en_us", "cjk" }
      vim.opt_local.wrap = true
      vim.opt_local.linebreak = true

      -- 复刻 Castel 的 <C-l>：在插入模式下修正上一个拼错的英文术语并跳回原处
      map("i", "<C-l>", "<C-g>u<Esc>[s1z=`]a<C-g>u", "快速修正上一个英文拼写错误")

      -- Typst 专用智能 <Tab> / <S-Tab>（修复 LazyVim 默认 <Tab> 只认 vim.snippet 不认 LuaSnip 的问题）：
      --   1. LuaSnip 可展开（thm/dbt/ptd/exr/solx）或有下一占位符（含嵌套与 #incfig 图名选中）-> 展开/跳转
      --   2. 在数学公式内无活动占位符 -> Tabout 跳出闭合括号或闭合 $
      --   3. 其他情况回退到 vim.snippet 或普通 Tab
      local function smart_tab()
        local ok_ls, ls = pcall(require, "luasnip")
        if ok_ls and ls.expand_or_locally_jumpable() then
          ls.expand_or_jump()
          return
        end
        if vim.fn.mode() == "i" and mathzone.in_mathzone() then
          local row, col = unpack(vim.api.nvim_win_get_cursor(0))
          local line = vim.api.nvim_get_current_line()
          local rest = line:sub(col + 1)
          local target = rest:find("[%$%)%]%}]")
          if target then
            vim.api.nvim_win_set_cursor(0, { row, col + target })
            return
          end
          -- 多行行间公式：向下寻找闭合 $
          local last_ln = math.min(vim.api.nvim_buf_line_count(0), row + 30)
          for ln = row + 1, last_ln do
            local txt = vim.api.nvim_buf_get_lines(0, ln - 1, ln, false)[1] or ""
            local dpos = txt:find("%$")
            if dpos then
              vim.api.nvim_win_set_cursor(0, { ln, dpos })
              return
            end
          end
        end
        if vim.snippet and vim.snippet.active({ direction = 1 }) then
          vim.snippet.jump(1)
          return
        end
        local key = vim.api.nvim_replace_termcodes("<Tab>", true, false, true)
        vim.api.nvim_feedkeys(key, "n", false)
      end

      local function smart_stab()
        local ok_ls, ls = pcall(require, "luasnip")
        if ok_ls and ls.locally_jumpable(-1) then
          ls.jump(-1)
          return
        end
        if vim.snippet and vim.snippet.active({ direction = -1 }) then
          vim.snippet.jump(-1)
          return
        end
        local key = vim.api.nvim_replace_termcodes("<S-Tab>", true, false, true)
        vim.api.nvim_feedkeys(key, "n", false)
      end

      map({ "i", "s" }, "<Tab>", smart_tab, "Castel Typst: LuaSnip 展开/跳转 + 数学区 Tabout")
      map({ "i", "s" }, "<S-Tab>", smart_stab, "Castel Typst: 跳回上一个 Snippet 占位符")

      -- 智能 Alt+m（注意：终端 Neovim 中 <C-m> 等价于回车 <CR>，故绝不占用 <C-m>！）：
      --   1. 正文按一次 Alt+m -> 插入 `$|$` 并立即切换英文输入法
      --   2. 空 `$|$` 内再按一次 Alt+m -> 自动升级为 Typst 行间独立公式块 `$\n  |\n$`
      map("i", "<A-m>", function()
        ime.switch_to_en()
        local line = vim.api.nvim_get_current_line()
        local col = vim.api.nvim_win_get_cursor(0)[2]
        local before = col > 0 and line:sub(col, col) or ""
        local after = col < #line and line:sub(col + 1, col + 1) or ""
        if before == "$" and after == "$" then
          local keys = vim.api.nvim_replace_termcodes("<CR>  <CR><Up><End>", true, false, true)
          vim.api.nvim_feedkeys(keys, "n", false)
        else
          local keys = vim.api.nvim_replace_termcodes("$$<Left>", true, false, true)
          vim.api.nvim_feedkeys(keys, "n", false)
        end
      end, "智能插入行内公式 / 空公式内连按升级为行间公式")

      -- Alt+M：直接插入行间独立公式块并立即切英文
      map("i", "<A-M>", function()
        ime.switch_to_en()
        local keys = vim.api.nvim_replace_termcodes("<CR>$<CR>  <CR>$<Up><End>", true, false, true)
        vim.api.nvim_feedkeys(keys, "n", false)
      end, "插入行间公式块并切换英文输入法")

      -- 复刻 Castel 的 <C-f>：一键新建并插入矢量图（SVG）
      map("i", "<C-f>", function()
        insert_figure(opts.scripts_dir)
      end, "新建并插入矢量插图 (#incfig)")

      -- 中文课堂神器 <A-p> / <leader>tf：一键将剪贴板截图/图片保存到 figures/ 并插入 #incfig
      map("i", "<A-p>", function()
        paste_clipboard_figure(opts.scripts_dir)
      end, "粘贴剪贴板截图并插入 #incfig")
      map("n", "<leader>tf", function()
        paste_clipboard_figure(opts.scripts_dir)
      end, "粘贴剪贴板截图并插入 #incfig")
      map("n", "<leader>ts", function()
        insert_figure(opts.scripts_dir)
      end, "新建 SVG 矢量图并唤起 Inkscape")
      map("n", "<leader>te", function()
        local helper = opts.scripts_dir and (opts.scripts_dir .. "/fig_helper.py") or nil
        if not helper or vim.fn.filereadable(helper) ~= 1 then
          return
        end
        vim.fn.jobstart({
          "python",
          helper,
          "edit",
          "--source-file",
          vim.fn.expand("%:p"),
          "--line",
          vim.api.nvim_get_current_line(),
          "--latest",
        }, { detach = true })
      end, "在 Inkscape 中二次编辑光标行或最近的 SVG")

      -- Normal 模式工作流快捷键
      map("n", "<leader>tp", "<cmd>TypstPreview<CR>", "启动或重新打开 Typst 浏览器实时预览")
      map("n", "<leader>tx", "<cmd>TypstPreviewStop<CR>", "停止 Typst 实时预览")
      map("n", "<leader>tb", function()
        compile_typst_pdf(false)
      end, "编译当前课程/文件 PDF（含草稿标记与汇总页）")
      map("n", "<leader>tB", function()
        compile_typst_pdf(true)
      end, "编译终稿 PDF（--input draft=false 隐藏草稿）")
      map("n", "<leader>tr", function()
        open_review_picker(opts.scripts_dir)
      end, "课后待补清单一键跳转（存疑/证明待补/未解习题）")
      map("n", "<leader>tm", lsp.pin_course_master, "锁定当前课程 master.typ 为主文件")
      map("n", "<leader>tu", lsp.unpin_main, "取消 Tinymist 主文件锁定")
      map("n", "<leader>ti", ime.toggle, "开关数学区输入法自动切换")
    end,
  })
end

return M
