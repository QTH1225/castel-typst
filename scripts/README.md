# `scripts/` 跨平台命令行工具说明

Castel 原版工作流强依赖 Linux 下的 Rofi + Google Calendar + `inkscape-figures`（X11）。本目录使用**纯 Python 3 标准库**重写了最核心的课程与插图管理流，在 Windows / macOS / Linux 下开箱即用。

---

## 1. `castel_notes.py`：课程与讲义管理

### 初始化一门新课程（自动建目录与 `info.yaml` / `master.typ`）
```bash
python scripts/castel_notes.py init-course real-analysis \
  --title "实分析" \
  --short-title "实分析" \
  --author "你的名字" \
  --instructor "张老师" \
  --semester "2026 秋季"
```
默认创建在 `courses/real-analysis/`（`courses/` 已写入 `.gitignore`，不会误传个人笔记到配置仓库）。

### 课前一键新建下一讲（自动递增 `lec_02.typ` 并同步 `master.typ`）
```bash
python scripts/castel_notes.py new-lec courses/real-analysis --topic "Lebesgue 测度与可测集"
```

### 编译全部讲义或仅编译最近 N 讲（Castel 极速模式）
```bash
# 编译完整课程讲义
python scripts/castel_notes.py build courses/real-analysis

# 仅编译最近 2 讲（课程上百页时仍保持瞬间出图）
python scripts/castel_notes.py build courses/real-analysis --recent 2

# 监听保存实时编译
python scripts/castel_notes.py watch courses/real-analysis --recent 2
```

### 列出所有课程 / 手动同步 `master.typ`
```bash
python scripts/castel_notes.py list
python scripts/castel_notes.py sync-master courses/real-analysis
```

---

## 2. `fig_helper.py`：矢量插图辅助

```bash
# 生成标准化 SVG 坐标系画布并输出 Typst 插入代码
python scripts/fig_helper.py create epsilon-delta \
  --dir courses/real-analysis/figures \
  --caption "函数极限的 ε-δ 几何意义" \
  --open
```

执行后会创建 `epsilon-delta.svg`（可选自动唤起 Inkscape 或 Ipe），并输出可直接粘贴进讲义的 Typst 语句：
```typst
#incfig(image("../figures/epsilon-delta.svg", width: 78%), caption: [函数极限的 ε-δ 几何意义]) <fig:epsilon-delta>
```
