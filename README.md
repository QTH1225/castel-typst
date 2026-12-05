# castel-typst

> **面向中文用户的 Typst 数学课堂速记与课后整理工作流**（v1.0 主推 **Windows + VS Code + Tinymist**，另附 Neovim 进阶配置）。

[![Typst](https://img.shields.io/badge/Typst-0.13%2B-239dad.svg)](https://typst.app/)
[![VS Code](https://img.shields.io/badge/VS%20Code-Native%20Extension-3b82f6.svg)](#二1-分钟一键上手windows--vs-code)
[![License: MIT](https://img.shields.io/badge/License-MIT-22c55e.svg)](./LICENSE)

[Gilles Castel](https://castel.dev) 用 `Vim + UltiSnips + LaTeX + Inkscape + Rofi` 实现了跟上教授板书速度的数学笔记，但中文用户直接套用会遇到三道门槛：**中英文与数学/代码高频切换打断思路**、**课堂留坑与课后整理脱节**、**Windows 下画图与截图插图配置繁琐**。

社区已有不少优秀的单点工具（[Herman Typst Snippets](https://2025.jskherman.com/blog/typst-snippets/)、[Typst Math](https://marketplace.visualstudio.com/items?itemName=surv.typst-math)、[Chengsi](https://typst.app/universe/package/chengsi/)、[Smart IME](https://github.com/OrangeX4/vscode-smart-ime)），因此 **`castel-typst` 不靠堆片段或卷排版模板竞争，而是聚焦把“中文连续输入、课堂留坑→课后收口、极速绘图/截图”三条链路整合成零配置负担的单一工作流**（详见 [`docs/BENCHMARK.md`](./docs/BENCHMARK.md)）。

---

## 一、三大核心亮点

### 1. Typst 三模态智能输入法与 Smart Tab（少误切、少中断）
内置本地 VS Code 原生扩展 **`castel-typst.typst-smart-ime`**（零 `HyperScopes` / 外部 `im-select` 依赖，原生兼容单布局微信输入法、小狼毫 Rime 与微软拼音）：
- **严格对照 Typst 三模态语法（Markup / Math / Code）**：进入 `$...$` 数学区、`#theorem(title: ...)` 代码参数区、`<thm:foo>` 标签与 `@fig:foo` 引用区自动切英文；而正文、注释、`"中文"` 字符串与 `[中文]` 内容块内自动保持中文；
- **移动光标 120ms 防抖**：按 `Ctrl+m` / `￥` / `Tab` 主动进出时 `0ms` 立刻切换，方向键或鼠标随手扫过已有公式时不乱闪切；
- **数学区微高亮提示**：光标位于 `$...$` 内时显示极淡边框，不污染用户配色设置；
- **Obsidian LaTeX Suite 同款平衡感知 `Tab`（Tabout）**：插完图按 `Tab` 整段高亮选中 `[图题]` 改名、再按 `Tab` 跳下一行；公式内即使嵌套触发了自动缩写，按 `Tab` 依然逐层跳出括号与闭合 `$` 并恢复中文。

### 2. 课堂速记 → 课后整理闭环（不只做排版，服务完整学习过程）
- **课堂 1 秒留坑**：空行输入 **`？？`**（中文直接触发）或 `dbt` / `ptd` / `exr` / `solx` 插入 `#doubt[...]`（存疑）、`#proof-todo[...]`（证明待补）、`#exercise[...] <ex:2.1>` 与 `#solution(ex: <ex:2.1>)[...]`（习题与解答双向关联）；
- **PDF 原生自动汇总**：`master.typ` 末尾内置 `#review-summary()`，利用 Typst 原生 `query()` 自动汇总全课程未处理的存疑、待补证明与未配对解答的标记习题（点击页码直达原位）；导出正式终稿时加 `--final`（`--input draft=false`）一键隐藏所有草稿标记；
- **编辑器一键跳转 & CLI 复盘**：VS Code 按 **`Alt+R`** 弹出全课程待补清单回车直达对应文件与行号；CLI `python scripts/castel_notes.py review <course> --export review.md` 可导出 Markdown 复习清单。

### 3. Castel 风格极速绘图与截图闭环
- **Inkscape 矢量画图（`Alt+D` / `Alt+U`）**：先写中文图题（或空行）按 `Alt+D` 瞬间生成 `#incfig(...)` 并唤起后台预热的 Inkscape 标准化画布（默认字体已对齐 `New Computer Modern` + `Noto Serif CJK SC`）；画图时 `Ctrl+S` 实时刷新 Typst 预览，`Ctrl+W` 无闪屏回到编辑器后按 **`Tab`** 改图名；`Alt+U` 随时二次编辑，支持自动裁白边；
- **剪贴板 / PixPin 截图 1 键插图（`Alt+I`）**：截图后直接按 `Alt+I` 自动落盘 PNG 到 `figures/` 并插入 `#incfig(...)`，按 `Tab` 改中文图名。

---

## 二、1 分钟一键上手（Windows + VS Code）

### 1. 一键安装（无损备份原配置，随时可回滚）

```powershell
# 自动安装本地扩展 typst-smart-ime、Typst Snippets、快捷键与 Tinymist 配置
powershell -ExecutionPolicy Bypass -File scripts\install_vscode.ps1

# 如需完全还原，一键卸载并恢复备份：
# powershell -ExecutionPolicy Bypass -File scripts\install_vscode.ps1 -Uninstall
```

安装完成后在 VS Code 按 **`Ctrl+Shift+P` → `Developer: Reload Window`**，打开 `test/snippet-playground.typ` 按 **`Alt+P`** 即可开启右侧实时预览体验。

> 依赖提示：安装脚本会自动检测并安装 `myriad-dreamin.tinymist` 与 `orangex4.hsnips`；如需命令行编译 PDF，可安装 [Typst CLI](https://github.com/typst/typst/releases)（`>= 0.13`）。Neovim 用户请见 [`editor/nvim/README.md`](./editor/nvim/README.md)。

### 2. 运行端到端验证套件

```powershell
.\test\run_tests.ps1
```

### 3. 课程与课后整理 CLI 常用命令

```bash
# 1. 初始化一门新课程（默认放在 courses/ 下）
python scripts/castel_notes.py init-course real-analysis \
  --title "实分析" --short-title "实分析" --author "你的名字" --semester "2026 秋季"

# 2. 课前新建下一讲（自动同步 master.typ）
python scripts/castel_notes.py new-lec courses/real-analysis --topic "Lebesgue 测度"

# 3. 课后扫描全课程未处理的存疑 / 待补证明 / 未解习题（可导出 Markdown 清单）
python scripts/castel_notes.py review courses/real-analysis --export review.md

# 4. 课堂增量编译最近 2 讲 / 期末导出干净终稿（隐藏草稿框与汇总页）
python scripts/castel_notes.py build courses/real-analysis --recent 2
python scripts/castel_notes.py build courses/real-analysis --final -o courses/real-analysis/final.pdf
```

---

## 三、目录结构

```text
castel-typst/
├── templates/                  # 零依赖原生 Typst 中文数学模板（兼容 0.13 / 0.14）
│   ├── lib.typ                 # 统一导出入口（#import "/templates/lib.typ": *）
│   ├── preamble.typ            # 中文排版底座、页眉页脚、封面目录、讲次分隔栏
│   ├── theorems.typ            # 原生中文定理/证明/习题与解答关联盒子 + 跨章 @label 引用
│   ├── review.typ              # 课堂存疑 #doubt / #proof-todo 与 #review-summary() 自动汇总
│   ├── math-macros.typ         # 高频数学记号与算子宏
│   ├── figures.typ             # #incfig 与并排双图辅助
│   ├── figure-template.svg     # 标准化 Inkscape 矢量画布（对齐正文字体）
│   └── course-template/        # 新建课程脚手架（info.yaml / master.typ / lec_01.typ）
├── editor/
│   ├── vscode/                 # v1.0 主推：原生扩展 typst-smart-ime + Snippets + 键位配置
│   └── nvim/                   # 进阶选配：Neovim 0.10/0.11+（Tinymist / Tree-sitter / LuaSnip）
├── ime/                        # Windows 原生三层中英文切换脚本与 Rime 配置
├── scripts/
│   ├── install_vscode.ps1      # Windows + VS Code 一键安装/回滚脚本
│   ├── castel_notes.py         # init-course / new-lec / sync-master / review / build / watch
│   └── fig_helper.py           # Inkscape 常驻预热画图 / 剪贴板存图 / 自动裁白边
├── docs/
│   ├── BENCHMARK.md            # 生态定位对比与可复现实测基准
│   ├── ARCHITECTURE.md         # 架构对照与技术决策
│   ├── SNIPPETS_CHEATSHEET.md  # 缩写速查表
│   └── DRAWING_WORKFLOW.md     # 中文数学矢量画图指南
└── test/                       # 双讲《实分析导论》示例、练习场与自动化测试套件
```

---

## 致谢

致敬 [Gilles Castel (1998–2022)](https://castel.dev)，同时感谢 [Typst](https://typst.app)、[Tinymist](https://github.com/Myriad-Dreamin/tinymist)、[HyperSnips](https://github.com/OrangeX4/hsnips) 与社区前辈的开源探索。
