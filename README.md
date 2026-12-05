# castel-typst

> **面向中文用户的 Typst 极速学术写作与排版工作流**（笔记与论文通用 · 主推 **Windows + VS Code + Tinymist**，另附 Neovim 可选配置）。

[![Typst](https://img.shields.io/badge/Typst-0.13%2B-239dad.svg)](https://typst.app/)
[![VS Code](https://img.shields.io/badge/VS%20Code-Native%20Extension-3b82f6.svg)](#一1-分钟一键安装windows--vs-code)
[![License: MIT](https://img.shields.io/badge/License-MIT-22c55e.svg)](./LICENSE)

受 [Gilles Castel](https://castel.dev) 实时数学写作工作流启发，`castel-typst` 专为**中文数学笔记与学术论文写作**打磨，把**快捷输入**与**美观中文排版**打包成开箱即用的一体化方案：

- **无感中英文切换 + Smart Tab**：内置轻量 VS Code 扩展 `typst-smart-ime`，进入公式 `$...$`、代码参数 `#...(...)`、交叉/文献引用 `@...` 或标签 `<...>` 时自动切英文；回到正文、`"中文"` 与 `[中文]` 时自动恢复中文，并支持 Obsidian LaTeX Suite 同款 `Tab` 智能跳出。
- **1 键 Inkscape 矢量画图 & 1 键截图插图**：`Alt+D` 秒开后台预热的 Inkscape 标准化画布，`Alt+I` 一键将剪贴板/PixPin 截图落盘插入 `#incfig(...)`，插完直接按 `Tab` 改中文图名。
- **零依赖美观中文学术排版**：内置跨平台中英文字体链、全段首行缩进、学术三线表、带章节编号的定理/证明盒子、编号公式（`式 (1)`）与 **GB/T 7714-2015 国标参考文献**，无需安装任何第三方 Typst 包，离线即可毫秒级实时预览。

---

## 一、1 分钟一键安装（Windows + VS Code）

在仓库根目录打开 PowerShell 执行：

```powershell
powershell -ExecutionPolicy Bypass -File scripts\install_vscode.ps1
```

安装脚本会自动完成以下全部工作（首次修改前自动备份你的 `settings.json` / `keybindings.json` 并**完整保留原有注释**）：
1. 安装本地原生扩展 `castel-typst.typst-smart-ime`（含 Windows 三层中英文切换器，兼容微信输入法、小狼毫 Rime、微软拼音）；
2. 部署 179 条数学与论文片段 `typst.hsnips`；
3. 合并快捷键与 Tinymist 配置，并自动检测/安装市场扩展 `myriad-dreamin.tinymist` 与 `orangex4.hsnips`。

> **激活步骤**：脚本跑完后，在 VS Code 按 **`Ctrl+Shift+P`** → 执行 **`Developer: Reload Window`**，打开 `test/snippet-playground.typ` 按 **`Alt+P`** 开启右侧实时预览即可体验。
>
> **一键卸载回滚**：`powershell -ExecutionPolicy Bypass -File scripts\install_vscode.ps1 -Uninstall`
> 卸载只撤销仍与安装记录一致的条目，保留后来新增或修改的设置、快捷键和片段。旧版安装缺少逐项记录时，卸载会移除本地扩展并保留这些文件及其备份。

---

## 二、核心操作教程（看一遍就会用）

### 1. 极速输入公式与 Smart Tab 跳出

| 你想做什么 | 操作方式 | 实际效果 |
| :--- | :--- | :--- |
| **写行内公式** | 按 **`Ctrl+m`**（或中文下按 `Shift+4` 打 **`￥`**） | 自动插入 `$|$` 并**切为英文输入法**，当前公式出现极淡边框提示 |
| **升级/新建行间公式** | 空 `$|$` 内**再按一次 `Ctrl+m`**（或直接按 **`Ctrl+Shift+m`**） | 自动展开为多行行间公式 `$\n  |\n$` 并保持英文 |
| **写带编号的论文公式** | 空行输入 **`eq`** + **`Tab`** | 展开为 `$\n  |\n$ <eq:标签>`，自动编号 `(1)` 并可用 `@eq:标签` 引用 |
| **公式里插中文条件** | 公式内敲 **`tt`** 或 **`text`** | 展开为 `"|"` 并**自动切回中文**（如 `$ x "且" y $`），按 **`Tab`** 跳出 `"` 恢复英文 |
| **跳出括号与公式** | 连按 **`Tab`**（平衡感知 Tabout） | 即使嵌套触发了 `x1`/`sr`/`sq` 等自动缩写，仍能逐层跳出 `)` / `]` / `}` 和单/多行闭合 **`$`**，**自动切回中文**继续写正文 |
| **修改旧公式不乱切** | 用方向键/鼠标扫过已有公式 | 内置 **120ms 防抖**：快速路过不乱闪切，光标停在公式里才平稳切英文 |

---

### 2. 快速插入 Inkscape 矢量图（Castel 同款流）

已内置 `templates/figure-template.svg`（140mm × 80mm 学术比例画布，默认字体已对齐正文 `New Computer Modern` + `Noto Serif CJK SC`）与 Inkscape 后台预热进程：

1. **新建并唤起画布（`Alt+D`）**：
   - 在 VS Code 空行直接按 **`Alt+D`**（也可以先敲好中文图题再按 `Alt+D`，图题会自动填入）；
   - 当前行自动生成 `#incfig(image("figures/...", width: 78%), caption: [...]) <fig:...>` 并自动把 Inkscape 画布提到最上层。
2. **画图与实时预览（`Ctrl+S` → `Ctrl+W`）**：
   - 画图过程中随时按 **`Ctrl+S`**：纯保存不关窗，VS Code 右侧 Typst 预览**实时刷新**；
   - 画完回到笔记：左手原地连按 **`Ctrl+S` → `Ctrl+W`**（关闭当前画布窗口，后台预热进程继续常驻，焦点平稳交还 VS Code；不要按 `Ctrl+Q`）。
3. **快速改中文图名（`Tab` → 打字 → `Tab`）**：
   - 回到 VS Code 后按一下 **`Tab`**，自动**整段高亮选中 `[图题]`** 里的默认名称；
   - 直接输入中文图名覆盖 → 再按 **`Tab`** 直接跳到下方新空行继续写作。
4. **随时二次改图 & 裁白边**：
   - **二次编辑**：光标移到 `#incfig(...)` 那一行按 **`Alt+U`** 直接在 Inkscape 中重开该图；在其他行按 **`Alt+U`** 会弹出本目录全部 SVG 列表（按最近修改排序）供选择；
   - **自动裁白边**：按 **`Ctrl+Alt+C`**，调用 Inkscape CLI 自动紧贴图形边缘裁剪留白。

> **Inkscape 顺手小贴士**：
> - 首次进 Inkscape 按一次 **`F12`** 藏起右侧停靠栏，画布打开更快、无侧栏挤压闪烁；
> - 常用画图键：`B`（贝塞尔/折线）· `P`（铅笔）· `S`（选择）· `N`（节点微调）· `E`（圆/椭圆）· `R`（矩形）· `T`（文字）· `5`（画布居中）· `Ctrl+滚轮`（缩放）；
> - 若 Inkscape 未加入系统 PATH，脚本会自动探测常见安装路径与 Windows 注册表，也可通过环境变量 `CASTEL_INKSCAPE_PATH` 手动指定 `inkscape.exe` 路径。

---

### 3. 快速插入截图（PixPin / 系统截图 / 本地图片）

无需手动保存、不用记路径、不用切英文：

1. 用任意截图工具把图片截进剪贴板（例如 **PixPin `Ctrl+~`**、`Win+Shift+S`、微信截图），或在资源管理器中直接 **`Ctrl+C`** 复制已有图片文件；
2. 切回 VS Code，在空行（或先打好中文图题）按 **`Alt+I`**；
3. 脚本自动将图片保存到同级/课程的 `figures/` 目录并插入 `#incfig(image("figures/...", width: 78%), caption: [...]) <fig:...>`；
4. 按 **`Tab`** 整段选中图名改中文 → 再按 **`Tab`** 跳到下一行。

---

### 4. 交叉引用与参考文献（写论文 & 长讲义）

Typst 原生统一用 **`<标签>` + `@标签`** 完成一切交叉引用与文献引用，无需像 LaTeX 那样运行多遍 BibTeX/Biber：

1. **给公式、图、表、定理、章节打标签**：
   - **编号公式**：空行敲 `eq` + `Tab` → `$ ... $ <eq:rot-norm>`（自动编号 `(1)`）
   - **插图**：`Alt+D` / `Alt+I` 已自动附上 `<fig:名称>`
   - **三线表**：空行敲 `tbl` + `Tab` → 自动生成顶置表题的三线表与 `<tab:名称>`
   - **定理/定义/引理**：空行敲 `thm` / `def` / `lem` + `Tab` → 自动带上 `<thm:名称>`（章节联动编号，如 `定理 1.2`）
   - **章节标题**：在标题后加 `<sec:intro>`
2. **正文一键引用（敲 `@` 即可）**：
   - 在中文正文里直接按 `Shift+2` 敲 **`@`** → **`typst-smart-ime` 瞬间自动切英文**，同时 **Tinymist 立刻弹出全文档所有标签与 `.bib` 文献的补全列表**；
   - 选中回车后按空格自动切回中文，编译后自动渲染为可点击跳转的中文编号：`@eq:rot-norm` → **式 (1)**、`@thm:supremum` → **定理 1.2**、`@fig:eps-delta` → **图 1**、`@tab:completeness` → **表 1**。
3. **参考文献（原生 BibTeX / 国标 GB/T 7714）**：
   - 在文档同目录放入标准的 `.bib` 文件（如 Zotero / 谷歌学术导出的 `refs.bib`，示例见 `test/demo-course/refs.bib`）；
   - 文末空行输入 **`bib`** + **`Tab`** 插入 `#bibliography("refs.bib")`（模板已默认配置中文标题「参考文献」与 `gb-7714-2015-numeric` 国标顺序编码样式，如需 IEEE/APA 等格式直接加 `style: "ieee"` 即可）；
   - 正文敲 **`@`** 自动列出全部文献条目并渲染为 `[1]`；需要“如 Rudin [1] 所示”式行内引用时，输入 **`cit`** + **`Tab`** 展开 `#cite(<key>, form: "prose")`。

---

## 三、VS Code 完整快捷键总表（仅 `.typ` 生效）

| 快捷键 | 功能说明 |
| :--- | :--- |
| **`Tab`** | **智能跳转（Smart Tab）**：有下一占位符时正常跳转；插图行按 `Tab` 选中整段 `[图题]` → 再按跳下一行；公式内逐层跳出括号与 `$` 并恢复中文 |
| **`Ctrl+m`** | 智能进/出公式：按 1 次插行内 `$|$`，空 `$|$` 内连按 2 次升级为行间块，公式内再按一键跳出 |
| **`Ctrl+Shift+m`** | 直接插入多行行间独立公式块 |
| **`Alt+D`**（或 `Ctrl+Alt+F`） | **新建 Inkscape 矢量图** 并自动插入 `#incfig(...)` |
| **`Alt+I`**（或 `Ctrl+Alt+V`） | **一键插入剪贴板 / PixPin 截图** 并保存至 `figures/` |
| **`Alt+U`**（或 `Ctrl+Alt+G`） | **二次编辑矢量图**（光标在 `#incfig` 行直接开该图，否则弹窗选图） |
| **`Alt+P`**（或 `Ctrl+Alt+P`） | 开启 VS Code 侧边栏实时预览（`typst-preview.preview`） |
| **`Alt+M`**（或 `Ctrl+Alt+M`） | 将当前文件（如 `master.typ`）锁定为主文件 |
| **`Ctrl+Alt+B`** / **`S`** / **`E`** | 浏览器预览 / 预览同步光标 / 导出当前 PDF |
| **`Ctrl+Alt+C`** | 自动裁去最近一张 SVG 的多余白边 |
| 点击右下角 **`Typst IME`** | 随时开关三模态自动英文切换（状态实时显示 `正文 [中文]` / `数学 [EN]` / `代码 [EN]`） |

---

## 四、高频 Snippets 速查表

### 1. 正文结构块（行首输入 + `Tab`）

| 触发词 | 展开内容 | 触发词 | 展开内容 |
| :--- | :--- | :--- | :--- |
| `thm` / `def` | `#theorem` 定理 / `#definition` 定义（带 `<thm:>`） | `eq` | 带编号标签的独立公式 `$ ... $ <eq:>` |
| `lem` / `prop` / `cor` | 引理 / 命题 / 推论盒子 | `tbl` | 学术三线表（表题置顶 + `<tab:>`） |
| `prf` / `exm` / `rmk` | 证明（带右对齐 QED）/ 例题 / 注记 | `bib` / `cit` | 国标参考文献 `#bibliography` / 行内 `#cite` |
| `exr` / `sol` | 习题 / 解答环境 | `fig` / `lec` | 手填 `#incfig` / 讲次分隔栏 `#lecture-header` |
| `sfig` / `pfig` | 片段版新建 Inkscape 图 / 剪贴板插图 | `mk` / `dm` / `￥` | 行内 / 行间公式（自动展开，无需按 `Tab`） |

### 2. 数学区自动展开（进入 `$...$` 后直接盲打，无需按 `Tab`）

| 分类 | 触发词 | Typst 展开结果 |
| :--- | :--- | :--- |
| **希腊字母** | `aa` `bb` `cc` `gg` `GG` `dd` `DD` `ome` | `alpha` `beta` `chi` `gamma` `Gamma` `delta` `Delta` `omega` |
| **希腊字母（`@`/`:`）** | `@e` `:e` `@z` `@t` `@T` `@k` `@l` `@L` `@m` `@r` `@s` `@S` `@o` `@O` `@p` `@x` `@f` `@y` | `epsilon` `eps` `zeta` `theta` `Theta` `kappa` `lambda` `Lambda` `mu` `rho` `sigma` `Sigma` `omega` `Omega` `pi` `xi` `phi.alt` `psi` |
| **上下标与分式根号** | `sr` `cb` `rd` `invs` `conj` `__` `ee` `//` `sq` | `^2` `^3` `^(|)` `^(-1)` `^*` `_(|)` `e^(|)` `(|)/(|)` `sqrt(|)` |
| **自动下标与索引** | `a1` `a_12` `xii` `xjj` `xnn` `npp` `ipp` `jpp` | `a_1` `a_(12)` `x_i` `x_j` `x_n` `_(n+1)` `_(i+1)` `_(j+1)` |
| **加粗、字体与中文** | `x,.` / `x.,` · `bf` `rm` `mcal` `mbb` · `tt`/`text`/`sts` | `bold(x)` · `bold(|)` `upright(|)` `cal(|)` `bb(|)` · `"|"` / `_("|")` |
| **后缀修饰** | `xbar` `xhat` `xdot` `xddot` `xvec` `xtilde` `xund` | `overline(x)` `hat(x)` `dot(x)` `dot.double(x)` `arrow(x)` `tilde(x)` `underline(x)` |
| **导数与积分** | `par`(Tab) `pa2` `pa3` `paxy2` `ddt` · `int` `dint` `oinf` `infi` `iint` `iiint` `oint` | 偏导/常导数、不定/定积分、$0\to\infty$、$-\infty\to\infty$、重/环路积分 |
| **逻辑、集合与算子** | `ooo` `+-` `...` `<->` `!>` `and` `orr` `inn` `=>` `=<` `iff` `===` `~=` `nabl` `xx` `**` `lim` | `infinity` `plus.minus` `dots.c` `arrow.l.r` `mapsto` `sect` `union` `in` `implies` `iff` `equiv` `approx` `nabla` `times` `dot.c` `lim_(| -> |)` |
| **矩阵、括号与量子** | `pmat` `bmat` `Bmat` `vmat` `Vmat` `case` `iden3` · `lr(` `lr[` `lr{` `lr\|` `lra` `norm` `mod` · `bra` `ket` `brk` `outp` | 各类矩阵、中文分段函数、动态 $N\times N$ 单位阵、自适应括号、范数/绝对值、狄拉克符号 |

> 完整 179 条片段列表见 [`docs/SNIPPETS_CHEATSHEET.md`](./docs/SNIPPETS_CHEATSHEET.md)。

---

## 五、模板排版与项目结构

### 零依赖模板用法（单篇论文 / 多讲课程均适用）

```typst
#import "/templates/lib.typ": *

#show: note-setup.with(
  title: "论文或讲义标题",
  short-title: "页眉简称",
  author: "你的名字",
  show-outline: true, // 论文若不需要目录可设为 false
)

= 引言 <sec:intro>

正文直接输入即可，如 @eq:euler 与 @rudin1976 所示：

$ e^(i pi) + 1 = 0 $ <eq:euler>

#bibliography("refs.bib")
```

### 课程与长文档 CLI（纯 Python 标准库）

```powershell
# 初始化课程 / 多章文档项目
python scripts\castel_notes.py init-course real-analysis --title "实分析" --author "你的名字"
# 新增下一讲并自动同步 master.typ
python scripts\castel_notes.py new-lec courses\real-analysis --topic "Lebesgue 测度"
# 全量编译 / 仅编译最近 2 讲加速预览
python scripts\castel_notes.py build courses\real-analysis
python scripts\castel_notes.py build courses\real-analysis --recent 2
# 运行全部离线自检测试
.\test\run_tests.ps1
```

### 仓库结构

```text
castel-typst/
├── templates/                  # 零依赖中文学术模板（兼容 Typst 0.13 / 0.14 / 0.15）
│   ├── lib.typ                 # 统一入口（#import "/templates/lib.typ": *）
│   ├── preamble.typ            # 字体链、首行缩进、三线表、编号公式、GB/T 7714 参考文献
│   ├── theorems.typ            # 中文定理/定义/引理/证明盒子与跨章交叉引用
│   ├── math-macros.typ         # 高频数学宏（RR, eps, norm, inner, pdv...）
│   ├── figures.typ             # #incfig 与 #side-by-side 双图排版
│   ├── figure-template.svg     # 标准化 Inkscape 画布（对齐正文字体）
│   └── course-template/        # 多章讲义脚手架
├── editor/
│   ├── vscode/                 # 主推：原生扩展 typst-smart-ime + Snippets + 快捷键
│   └── nvim/                   # 可选：Neovim 0.10/0.11+（Tinymist / Tree-sitter / LuaSnip）
├── ime/                        # Windows 原生三层中英文切换器与 Rime 配置
├── scripts/
│   ├── install_vscode.ps1      # Windows + VS Code 1 分钟一键安装/回滚脚本
│   ├── fig_helper.py           # Inkscape 常驻预热画图 / 剪贴板存图 / 自动裁白边
│   └── castel_notes.py         # 多讲课程初始化、加讲与增量编译 CLI
├── docs/                       # 架构设计、完整 Snippets 速查表、矢量画图指南
└── test/                       # 双讲示例（含矢量图、编号公式、三线表、refs.bib）与练习场
```

---

## 致谢

致敬 [Gilles Castel (1998–2022)](https://castel.dev)，同时感谢 [Typst](https://typst.app)、[Tinymist](https://github.com/Myriad-Dreamin/tinymist) 与 [HyperSnips for Math](https://github.com/OrangeX4/hsnips)。
