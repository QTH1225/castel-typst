# `castel-typst` 生态定位与实测验证基准（Benchmark）

## 一、与现有 Typst 生态项目的定位边界

在决定做成开源项目前，必须明确“哪些已有成熟轮子、哪些才是本项目的独特价值”：

| 已有方案 | 已覆盖能力 | `castel-typst` 的关系与差异化 |
| :--- | :--- | :--- |
| [Herman Typst Snippets](https://2025.jskherman.com/blog/typst-snippets/) | 将 Castel 的英文片段移植到 HyperSnips / UltiSnips / LuaSnip | **不靠堆片段数量竞争**：Typst 原生支持 `a/b` 分数与简洁矩阵语法，本项目重点解决中文输入冲突、Smart Tab 跳出与全流程闭环 |
| [Typst Math (`surv.typst-math`)](https://marketplace.visualstudio.com/items?itemName=surv.typst-math) | VS Code 内联公式符号渲染与数学补全 | **互补关系**：可与本项目同时安装，前者优化公式阅读，后者解决中文课堂高速输入、插图与课后整理 |
| [Chengsi (`@preview/chengsi`)](https://typst.app/universe/package/chengsi/) | 优雅的中英双语数学笔记排版模板（需 Typst 0.15+） | **排版层不重复卷**：本项目自带零依赖轻量讲义模板，核心壁垒放在课堂交互与学习闭环；熟悉后可按需替换正文排版模板 |
| [Smart IME (`OrangeX4/vscode-smart-ime`)](https://github.com/OrangeX4/vscode-smart-ime) | 基于 `HyperScopes` + 外部 `im-select.exe` 的中英切换 | **面向 Typst 深度定制**：零 `HyperScopes`/`im-select` 依赖、原生适配国内单布局微信输入法/小狼毫，内置 **Typst 三模态（正文/数学/代码）状态机 + 移动光标防抖 + 数学区微高亮 + Smart Tab Tabout** |

---

## 二、v1.0 收窄目标与三大核心指标

v1.0 主战场聚焦 **Windows + VS Code + Tinymist**，通过一键安装脚本 `scripts/install_vscode.ps1` 将新用户首次上手耗时压到 **1 分钟以内**（Neovim 方案保留在 `editor/nvim/` 供进阶用户选用）。

核心工程验证指标：
1. **输入连续性**：中英文手动切换次数、方向键/鼠标修改旧公式时的误切换次数、中文输入法候选词误触发次数；
2. **学习闭环效率**：课堂留下“存疑/待补”所需按键数，以及课后定位全部未补条目的耗时；
3. **插图闭环速度**：从截图/起草几何图到写入 `#incfig(...)`、重命名中文图题并看到右侧预览刷新的总耗时。

---

## 三、标准实测对比任务（可复现）

使用同一段包含 **中文推导 + 行内/行间积分与矩阵 + 定理环境 + 课堂存疑标记 + 1 幅几何草图** 的课堂笔记任务，分别在三种配置下计时并记录中断次数：

### 测试文本模板（约 220 字 + 5 处公式 + 1 定理 + 1 存疑 + 1 图）

```typst
#theorem(title: "闭区间上连续函数的有界性")[
  设 $f in C([a, b])$，则存在常数 $M > 0$，使得对任意 $x in [a, b]$ 均有 $abs(f(x)) <= M$。
] <thm:bounded>

#doubt(topic: "有限覆盖细节")[
  此处从局部有界过渡到整体有界需补写 Heine-Borel 有限子覆盖步骤。
]

考虑旋转变换矩阵与积分恒等式：
$
  R(theta) = mat(delim: "(", cos theta, -sin theta; sin theta, cos theta),
  quad
  integral_0^(2 pi) norm(R(theta) u)^2 dd theta = 2 pi norm(u)^2.
$

#incfig(image("figures/bounded-demo.svg", width: 78%), caption: [闭区间覆盖示意图]) <fig:bounded-demo>
```

### 对照记录表（建议在本地实测后填入真实数据）

| 指标 | A. 纯 Typst + Tinymist | B. Typst + 通用片段（无智能 IME/插图） | C. `castel-typst` v1.0（本方案） |
| :--- | :---: | :---: | :---: |
| 首次环境配置耗时 | ~2 min | ~15–25 min（手工装 `im-select`/片段/键位） | **< 1 min**（`install_vscode.ps1` 一键安装） |
| 完整录入总耗时（秒） | _待测_ | _待测_ | _待测_ |
| 手动切换中英文次数 | _待测_（每次进出 `$` 均需手切） | _待测_ | **目标：0 次** |
| 片段误触发 / 方向键误切次数 | 0 | _待测_ | **目标：0 次**（三模态 + 120ms 防抖） |
| 绘图 → 插代码 → 改中文图题耗时 | _待测_（手建文件+手写路径） | _待测_ | **单键 `Alt+D` → `Ctrl+S`/`Ctrl+W` → `Tab` 改名** |
| 课后定位并收口全部待补耗时 | 人工翻找 | 人工翻找 | **单键 `Alt+R` / PDF 自动汇总页直达** |

> 欢迎在本地用 [test/snippet-playground.typ](../test/snippet-playground.typ) 跑一遍实测，并将你的真实秒数与痛点反馈到 Issue / PR。
