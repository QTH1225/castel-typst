# 中文输入法（IME）自动化配置指南

将 Gilles Castel 工作流改造成中文数学笔记，**最核心的一步就是消灭“中英文输入法高频切换”的摩擦**。本目录提供三层协同方案：

1. **进公式不拦截**：用 `Ctrl+m` 或中文 `￥`（Shift+4）直接展开 `$|$`，绕开拼音拦截 `mk`。
2. **数学区自动切英文**：进入 Typst `math` 节点自动切英文，离开回到中文正文（或进入公式内 `"中文"` 字符串）自动恢复中文。
3. **可选 Rime 标点优化**：在中文输入法下也能直接打出半角数学标点。

---

## 1. Windows 配置（`im-select.exe`）

1. 下载 [`im-select.exe`](https://github.com/daipeihust/im-select)（x64 版本），放到 PATH 目录（例如 `C:\Windows\System32` 或自定义工具目录）。
2. 在 Windows 设置中确保添加了一个**纯英文美式键盘（English - US，ID 通常为 `1033`）**，与中文输入法（如微软拼音，ID 通常为 `2052`）并列。
   > 注意：如果系统里只有一个“微软拼音”且靠 `Shift` 切换中英文，`im-select` 看到的始终是同一个语言 ID `2052`。务必在 Windows 设置 → 时间和语言 → 语言和区域中添加 `English (United States)` 键盘！
3. 运行本目录提供的检测脚本验证：

```powershell
.\ime\scripts\setup-im-select.ps1
```

脚本会自动检测 `im-select.exe` 是否可用，打印当前激活的输入法 ID，并给出填入 Neovim / VS Code 的配置值。

---

## 2. macOS 配置（`macism` 或 `im-select`）

推荐使用响应更快的 [`macism`](https://github.com/laishulu/macism)：

```bash
brew tap laishulu/homebrew
brew install macism
```

查询当前输入法 ID：
- 切换到英文后运行 `macism`，通常输出 `com.apple.keylayout.ABC`
- 切换到中文后运行 `macism`，通常输出 `com.apple.inputmethod.SCIM.ITABC`（搜狗/鼠须管会输出对应 ID）

将其填入 `editor/nvim` 的 `ime.en` 与 `ime.zh` 即可。

---

## 3. Linux 配置（`fcitx5`）

Linux 下直接依赖 `fcitx5-remote`，无需额外工具：
- `fcitx5-remote -c`：关闭中文输入法（切英文）
- `fcitx5-remote -o`：打开中文输入法（恢复中文）

`editor/nvim/lua/castel_typst/ime.lua` 已自动检测并支持 `fcitx5-remote`。

---

## 4. 可选：Rime 输入法数学写作补丁

如果你使用 **Rime（小狼毫 / 鼠须管 / fcitx5-rime）**，可参考 [`rime/typst_math.custom.yaml`](./rime/typst_math.custom.yaml)，将 `$`、`\`、`^`、`_`、`#` 等常用 Typst 符号设为中文模式下直出半角，大幅减少标点错误。
