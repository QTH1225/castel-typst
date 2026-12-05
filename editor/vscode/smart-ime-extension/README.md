# `typst-smart-ime` — Castel Typst Workflow & Smart IME（VS Code 原生扩展）

专为中文 Typst 数学课堂速记与课后复盘打造的零外部依赖 VS Code 扩展（`v0.5.0`）：

- **Typst 三模态智能输入法切换（Markup / Math / Code）**：
  - `$...$` 数学区、`#theorem(title: ...)` 代码参数区、`image("...")` / `#import "..."` 路径字符串、`<thm:...>` 标签与 `@fig:...` 引用区自动切换英文；
  - 正文、注释、`title: "中文"` 字符串、`[中文]` 内容块自动保持中文；
  - 内置 Windows 三层自适应切换器（`win_ime_switch.py`），原生兼容单布局微信输入法、小狼毫 Rime 与微软拼音；
  - 移动光标 **120ms 防抖**（方向键扫过旧公式不乱闪切，主动进出 0ms 立即切换）+ 数学区微高亮提示。
- **Obsidian LaTeX Suite 同款平衡感知 Smart Tab（Tabout）**：
  - 插完 `#incfig` 后按 `Tab` 选中整段 `[图题]` 改名 → 再按 `Tab` 跳下一行；
  - 公式内按 `Tab` 逐层跳出括号与单/多行闭合 `$` 并恢复中文。
- **一体化绘图与复盘命令**：`Ctrl+m` 智能公式、`Alt+D` Inkscape 画图、`Alt+I` 剪贴板/截图插图、`Alt+U` 二次改图、`Alt+R` 全课程课后待补一键跳转。

## 安装方法

推荐使用仓库自带的一键脚本安装（自动配置扩展、Snippets、快捷键并备份原设置）：

```powershell
powershell -ExecutionPolicy Bypass -File scripts\install_vscode.ps1
```
