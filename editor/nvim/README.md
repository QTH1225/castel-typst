# Neovim 配置包（`castel-typst`）

本目录提供适用于 **Neovim 0.10 / 0.11+** 的模块化 Typst 中文笔记配置，核心能力包括：

1. **Tinymist LSP + `typstyle` 格式化 + 主文件 Pin（`:TypstPinMain`）**
2. **Tree-sitter 数学区检测（`mathzone.lua`）**：精准区分中文正文、数学公式、公式内中文字符串与代码块
3. **基于数学区的中文输入法自动切换（`ime.lua`）**：进公式自动切英文、出公式自动回中文、退 Normal 自动切英文（异步无阻塞）
4. **全套 Castel 风格 Typst Auto-snippets（`luasnippets/typst.lua`）**：支持中文输入法下按 `￥`（Shift+4）或 `Ctrl+m` 秒进公式

---

## 依赖清单

- Neovim >= 0.10（推荐 0.11+）
- `tinymist`（可通过 Mason `:MasonInstall tinymist` 或官网安装）
- `nvim-treesitter` 并安装 Typst 解析器（`:TSInstall typst`）
- `L3MON4D3/LuaSnip`（开启 `enable_autosnippets = true`）
- 可选实时预览插件：`chomosuke/typst-preview.nvim`
- 输入法命令行切换工具：Windows/macOS 安装 `im-select`，Linux 安装 `fcitx5`（`fcitx5-remote`），详见 [`../../ime/README.md`](../../ime/README.md)

---

## 接入方式（以 `lazy.nvim` 为例）

在你的 Neovim 配置目录（如 `~/.config/nvim/lua/plugins/castel_typst.lua` 或 Windows `%LOCALAPPDATA%\nvim\lua\plugins\castel_typst.lua`）中加入：

```lua
local castel_nvim_dir = vim.fn.expand("~/castel-typst/editor/nvim") -- 修改为你的本地仓库路径

return {
  {
    "L3MON4D3/LuaSnip",
    opts = {
      enable_autosnippets = true,
      update_events = "TextChanged,TextChangedI",
    },
    config = function(_, opts)
      local ls = require("luasnip")
      ls.setup(opts)
      require("luasnip.loaders.from_lua").lazy_load({
        paths = { castel_nvim_dir .. "/luasnippets" },
      })
    end,
  },
  {
    "chomosuke/typst-preview.nvim",
    ft = "typst",
    version = "1.*",
    opts = {
      dependencies_bin = { ["tinymist"] = "tinymist" },
    },
  },
  {
    dir = castel_nvim_dir,
    name = "castel-typst",
    ft = "typst",
    config = function()
      require("castel_typst").setup({
        ime = {
          enabled = true,
          switch_in_math = true,
          -- Windows 默认：英文 1033，中文微软拼音 2052（可用 ime/scripts/setup-im-select.ps1 检测）
          -- macOS 示例：en = "com.apple.keylayout.ABC", zh = "com.apple.inputmethod.SCIM.ITABC"
        },
        scripts_dir = castel_nvim_dir .. "/../../scripts",
      })
    end,
  },
}
```

---

## 默认快捷键（Typst 缓冲区生效）

| 模式 | 快捷键 | 功能 |
| :--- | :--- | :--- |
| Insert | `<A-m>` | 智能进公式：按一次插行内 `$|$` 并切英文；空 `$|$` 内再按一次升级行间块（不占用终端 `<C-m>` 回车键） |
| Insert | `<A-M>` | 直接插入行间公式块 `$\n  |\n$` 并切英文 |
| Insert | `<C-l>` | 复刻 Castel 盲打拼写修正（仅修正英文术语，中文不标红） |
| Insert | `<C-f>` | 调用 `fig_helper.py` 新建/插入矢量图 `#incfig(...)` |
| Insert | `<A-p>` | 一键将剪贴板截图/图片保存到 `figures/` 并插入 `#incfig(...)` |
| Normal | `<leader>tp` | 启动或重新打开 `typst-preview.nvim` 浏览器实时预览 |
| Normal | `<leader>tx` | 停止 `typst-preview.nvim` 实时预览 |
| Normal | `<leader>tm` | 将当前文件或所在课程的 `master.typ` 设为 Tinymist 主文件 |
| Normal | `<leader>ti` | 手动开关数学区输入法自动切换 |
