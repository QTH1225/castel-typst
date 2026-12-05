# `castel-typst` 架构设计：Gilles Castel 原版 vs 中文 Typst 改造

本文档对照 Gilles Castel 于 2019 年在 [castel.dev](https://castel.dev) 提出的 1700 页数学笔记工作流，系统说明原版在中文环境下遇到的瓶颈，以及本仓库的改造方案。

---

## 一、核心模块逐项对照

| 工作流支柱 | Castel 原版（2019 / 英文 / Linux） | 中文环境核心痛点 | `castel-typst` 现代改造 |
| :--- | :--- | :--- | :--- |
| **排版引擎** | LaTeX (`pdflatex`) | 中文需 `XeLaTeX` + `ctex`，单次编译慢 3~10 倍，长讲义实时预览卡顿 | **Typst 0.13+** 原生中文 + 毫秒级增量渲染，且零外部网络包依赖 |
| **编辑器与补全** | Vim + UltiSnips (Python) + VimTeX | UltiSnips 较老旧；中文正文输入 `mk` 会被拼音输入法拦截 | 双路线：**Neovim + LuaSnip + Tinymist** 与 **VS Code + HyperSnips + Tinymist** |
| **数学区检测** | `vimtex#syntax#in_mathzone()` | 公式内常穿插中文字符串（如 `$ x "且" y $`），容易误触发数学缩写 | Tree-sitter `math` 节点 / Tinymist `markup.math.typst` 作用域，并排除引号内字符串 |
| **中英文输入法** | 无此问题（纯拉丁字母） | 一页满是行内公式的中文笔记每分钟需切几十次输入法，彻底破坏心流 | **三层协同**：`Ctrl+m` / `￥` 绕过拼音进公式 + 数学区自动 `im-select` / `fcitx5-remote` + Rime 标点补丁 |
| **拼写检查** | `set spell` + `<C-l>` 一键修正 | 开启英文 `spell` 会把整页汉字标红 | `set spelllang=en_us,cjk`：汉字免标红，英文术语照常 `<C-l>` 盲打纠错 |
| **矢量画图** | Inkscape + `inkscape-figures` + X11 快捷键工具 | X11 快捷键脚本在 Windows/macOS 失效，且易与中文输入法冲突 | `scripts/fig_helper.py` 跨平台 SVG 管理 + 推荐 **Ipe（支持 XeLaTeX 中文）** / Excalidraw |
| **课程管理** | Rofi + Google Calendar + Arch/i3wm | 强绑定 Linux 桌面且依赖 Google Calendar API | 纯 Python 标准库 CLI `scripts/castel_notes.py`，跨平台一键建课/加讲/增量编译 |

---

## 二、中文输入法自动切换状态机（Neovim 版）

```mermaid
stateDiagram-v2
    [*] --> Normal_EN: 启动 Neovim (英文输入法)
    Normal_EN --> Insert_Text_ZH: 进入 Insert 且光标在中文正文 (恢复上次中文状态)
    Normal_EN --> Insert_Math_EN: 进入 Insert 且光标在 $...$ 内 (保持英文)
    Insert_Text_ZH --> Insert_Math_EN: 按 Ctrl+m / ￥ 或光标移入 $...$ (记录中文并异步切英文)
    Insert_Math_EN --> Insert_Text_ZH: 按 Tab 跳出 $...$ 或进入公式内引号 "..." (自动恢复中文)
    Insert_Text_ZH --> Normal_EN: 按 Esc 退出 Insert (记录中文并切英文)
    Insert_Math_EN --> Normal_EN: 按 Esc 退出 Insert (保持英文)
```

关键工程细节：
1. **全程异步无阻塞**：通过 Neovim 0.10+ 原生 `vim.system()` 调用 `im-select.exe` / `macism` / `fcitx5-remote`，不卡顿主线程输入。
2. **状态缓存去抖**：只在跨越 `text` ↔ `math` 区域边界时触发一次系统调用，绝不在每次击键时重复拉起外部进程。
3. **公式内中文字符串豁免**：在 Typst 公式中书写 `$ f(x) = 1 "若" x > 0 $` 时，一旦光标位于 `"..."` 字符串节点内部，`mathzone.in_mathzone()` 返回 `false`，既不误触数学缩写，也能自然切回中文输入法。

---

## 三、多讲义增量编译设计

为了像 Castel 一样在一门课累积到数百页后依然保持瞬间预览，`templates/course-template/master.typ` 与 `scripts/castel_notes.py` 采用统一的讲次列表区块：

```typst
// BEGIN LECTURES (auto-managed by castel_notes.py)
#let lecture-files = (
  "lectures/lec_01.typ",
  "lectures/lec_02.typ",
)
// END LECTURES
```

- 平时上课：`python scripts/castel_notes.py watch courses/real-analysis --recent 2`（只编译最近 2 讲）或在 Tinymist 中锁定 `master.typ`。
- 跨讲引用防崩溃：本讲内部直接使用 Typst 原生 `@thm:...`；引用更早讲次的定理时使用 `#cref(<thm:supremum>, fallback: "确界原理")`——全量编译自动渲染为可点击的 `定理 1.2`，而在 `--recent` 模式下若前讲未包含则优雅降级为提示文本，绝不中断编译。
- 期末复习：`python scripts/castel_notes.py build courses/real-analysis`（一键编译全学期完整讲义，自动生成目录与跨章交叉引用）。
