-- castel_typst 主入口：统一管理 LSP、Tree-sitter 数学区、输入法联动与快捷键
local M = {}

local default_opts = {
  lsp = {
    enabled = true,
    cmd = nil, -- nil 时优先使用 PATH 中的 tinymist，找不到则自动探测 VS Code 扩展自带的 tinymist.exe
    formatter_mode = "typstyle",
    export_pdf = "never", -- 配合 typst-preview.nvim 时建议设为 "never"；也可设为 "onSave"
  },
  ime = {
    enabled = true,
    switch_in_math = true, -- 进入 Typst 数学区自动切英文，离开自动恢复中文
    cmd = nil,             -- nil 时自动按系统探测 im-select / win_ime_switch.py / fcitx5-remote
    win_script = nil,      -- nil 时自动定位仓库内的 ime/scripts/win_ime_switch.py
    en = nil,              -- Windows im-select 默认 "1033"，macOS 默认 "com.apple.keylayout.ABC"
    zh = nil,              -- Windows im-select 默认 "2052"，macOS 默认 "com.apple.inputmethod.SCIM.ITABC"
  },
  keymaps = {
    enabled = true,
  },
  scripts_dir = nil, -- 指向仓库根目录下的 scripts/，用于 <C-f> 和 <A-p> 插图
}

local function detect_tinymist_bin()
  if vim.fn.executable("tinymist") == 1 then
    return "tinymist"
  end
  -- 自动复用 VS Code Tinymist 扩展自带的二进制文件（Windows/macOS/Linux）
  local home = vim.uv.os_homedir()
  if home then
    local matches = vim.fn.glob(home .. "/.vscode/extensions/myriad-dreamin.tinymist-*/out/tinymist*", false, true)
    for _, p in ipairs(matches) do
      if p:match("tinymist%.exe$") or p:match("/tinymist$") then
        return p
      end
    end
  end
  return "tinymist"
end

function M.setup(user_opts)
  local opts = vim.tbl_deep_extend("force", {}, default_opts, user_opts or {})

  -- 自动推导仓库目录中的 scripts/ 与 ime/scripts/win_ime_switch.py
  local this_file = debug.getinfo(1, "S").source:sub(2)
  local repo_root = vim.fn.fnamemodify(this_file, ":p:h:h:h:h:h")
  if not opts.scripts_dir then
    opts.scripts_dir = repo_root .. "/scripts"
  end
  if not opts.ime.win_script then
    opts.ime.win_script = repo_root .. "/ime/scripts/win_ime_switch.py"
  end
  if not opts.lsp.cmd then
    opts.lsp.cmd = detect_tinymist_bin()
  end

  M.opts = opts

  if opts.lsp.enabled then
    require("castel_typst.lsp").setup(opts.lsp)
  end

  if opts.ime.enabled then
    require("castel_typst.ime").setup(opts.ime)
  end

  if opts.keymaps.enabled then
    require("castel_typst.keymaps").setup(opts)
  end
end

return M
