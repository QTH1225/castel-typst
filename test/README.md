# `test/` 测试与示例套件

本目录用于验证 `castel-typst` 全部模板、跨讲义管理、中文排版、矢量插图、编辑器配置与 CLI 脚本是否工作正常。所有测试**完全离线可运行**（零外部网络包依赖）。

## 目录内容

- `demo-course/`：真实双讲中文数学课程示例《实分析导论》（含定义/定理/引理/命题/推论/证明/跨章交叉引用/矢量图/表格/复杂公式/`#doubt` 存疑/`#proof-todo` 待补证明/`#exercise`↔`#solution` 习题关联与文末 `#review-summary()` 汇总页）。
- `snippet-playground.typ`：交互式 Snippet、三模态输入法与画图练习场（打开即可亲手测试 `Ctrl+m`、`￥`、`Tab` 跳出、`aa`/`@e`/`sr`/`//`/`pa2`/`oinf`、`Alt+I`、`Alt+D`、`Alt+R` 等全套快捷键）。
- `test_workflow.py`：端到端自动化验证脚本，覆盖：
  1. 双讲总讲义全量（`draft=true`）、终稿（`draft=false`）与最近 1 讲增量（`mode=recent`）编译
  2. Snippet 练习场编译
  3. `castel_notes.py` 与 `fig_helper.py` 建课 → 加讲 → 建图 → 终稿编译 → `review` 扫描全流程测试
  4. VS Code JSON / `orangex4.hsnips` 真实解析器 / Typst 三模态与 Smart Tab 单元测试 / Neovim LuaJIT 语法校验
- `run_tests.ps1`：Windows PowerShell 一键测试入口。

## 运行测试

Windows PowerShell：
```powershell
.\test\run_tests.ps1
```

跨平台（Windows / macOS / Linux）：
```bash
python test/test_workflow.py
```

测试生成的 PDF 会保存在 `test/output/`（已被 `.gitignore` 忽略，不会污染 Git 仓库）。
