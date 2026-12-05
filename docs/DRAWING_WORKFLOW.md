# 中文数学笔记实时画图指南

Castel 原版在 Linux 上用 Inkscape + X11 快捷键劫持脚本画图；迁移到 Typst 与跨平台（Windows/macOS/Linux）环境后，Typst **原生极速支持 SVG 矢量图**，不再需要繁琐的 `.pdf_tex` 拆分导出流程。根据绘图复杂度，推荐以下 4 种方案组合使用：

---

## 方案 1：Inkscape + `scripts/fig_helper.py`（最接近 Castel 原版）

适合函数图像、几何区域、拓扑流形草图：

```bash
python scripts/fig_helper.py create epsilon-delta \
  --dir courses/real-analysis/figures \
  --caption "函数极限的 ε-δ 邻域" \
  --open
```

- 脚本会自动生成带标准坐标轴与箭头的 SVG 画布，并输出 `#incfig(...)` 语句。
- 在 Neovim 中可直接在 Insert 模式下按 `<C-f>` 输入图名自动触发。
- 保存 SVG 后，Tinymist 预览会在几十毫秒内自动刷新图像。
- **中文避坑**：文件名统一使用英文短横线（如 `cauchy-seq.svg`），图内中文文字使用系统已安装的中文字体（如 `Noto Sans CJK SC` / `SimHei`），即可清晰嵌入 PDF。

---

## 方案 2：Ipe（数学/几何专业矢量图首选）

[Ipe](https://ipe.otfried.org/) 是数学与计算机理论领域最顺手的跨平台矢量绘图工具，快捷键体系原生极强（无需 Castel 的 X11 hack）：

1. 在 Ipe 中点击 `Edit -> Document properties`：
   - 将 `TeX engine` 设为 **`xetex`**；
   - 在 `LaTeX preamble` 中加入 `\usepackage{ctex}`。
2. 直接在图里输入中文与 LaTeX 数学公式，按 `Ctrl+L` 即时渲染。
3. 保存为 `.svg`（或导出 `.pdf` 后用 `pdf2svg` 转为 `.svg`）放到课程 `figures/` 目录，用 `#incfig(image("../figures/xxx.svg", width: 78%), caption: [...])` 引入 Typst。

---

## 方案 3：Excalidraw / 平板手写混合流（课堂最快实战方案）

实操中，遇到教授板书画复杂三维曲面、纤维丛或交换图时，纯鼠标拉贝塞尔曲线容易跟不上节奏：
- 用 **Excalidraw**（支持导出透明背景 SVG）或 **iPad / 数位板** 快速手绘，导出 SVG/PNG 放入 `figures/` 目录；
- 回到讲义里一行 `#incfig(...)` 即可嵌入，兼顾“键盘公式极速”与“草图自由度”。

---

## 方案 4：纯代码画图（Typst `@preview/cetz` / `@preview/fletcher`）

如果你偏好像 TikZ 一样用代码精确绘图（交换图、函数曲线、图论），在联网环境下可在讲义中按需引入社区包：
- **CeTZ**（`@preview/cetz`）：Typst 世界的 TikZ，语法比 TikZ 简洁得多；
- **Fletcher**（`@preview/fletcher`）：专门画范畴论交换图、状态机与流程图。

> 注：本仓库核心 `templates/` 与 `test/` 刻意保持**零外部网络包依赖**，以确保离线环境与 GitHub CI 随时开箱编译。
