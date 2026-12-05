# VS Code 配置包（`castel-typst`）

本目录提供 **v1.0 主推方案：Windows + VS Code + Tinymist + HyperSnips for Math（`orangex4.hsnips`）+ 内置原生扩展 `typst-smart-ime`**。

---

## 1. 一键安装（推荐，1 分钟完成）

在仓库根目录执行：

```powershell
powershell -ExecutionPolicy Bypass -File scripts\install_vscode.ps1
```

脚本会自动备份你原有的 `settings.json` / `keybindings.json`（保留全部 JSONC 注释），安装本地扩展 `castel-typst.typst-smart-ime`、部署 `typst.hsnips`、合并快捷键与 Tinymist 配置，并检测市场扩展 `myriad-dreamin.tinymist` 与 `orangex4.hsnips`。

如需完全回滚：

```powershell
powershell -ExecutionPolicy Bypass -File scripts\install_vscode.ps1 -Uninstall
```

---

## 2. 核心快捷键一览（仅在 `.typ` 文件中生效）

| 快捷键 / 缩写 | 功能说明 |
| :--- | :--- |
| **`Tab`**（全流程 Smart Tab） | ① 插完图后按 `Tab` 选中整段 `[图题]` 改中文 → 再按 `Tab` 跳下一行；② 公式内平衡感知跳出 `)`/`]`/`}`/`"` 与闭合 `$` 并恢复中文；③ 正文紧贴闭合括号/引号时一键越过 |
| **`Ctrl+m`** | 智能进/出公式：按一次插行内 `$|$` 并切英文；空 `$|$` 内再按一次升级为行间 `$\n  |\n$`；公式内再按跳出 |
| **`Ctrl+Shift+m`** | 直接插入多行行间独立公式块 |
| **`￥`**（中文 `Shift+4`） | 自动展开为 `$|$` 并切英文 |
| **`Alt+P`** / `Ctrl+Alt+P` | 打开 Tinymist 侧边栏实时预览（`typst-preview.preview`） |
| **`Alt+M`** / `Ctrl+Alt+M` | 锁定当前文件（如 `master.typ`）为主文件 |
| **`Alt+D`** / `Ctrl+Alt+F` | **Castel 画图**：原地插入 `#incfig` 并唤起后台预热的 Inkscape 画布（`Ctrl+S` 保存刷新预览，`Ctrl+W` 关窗回编辑器后按 `Tab` 改图名） |
| **`Alt+I`** / `Ctrl+Alt+V` | **剪贴板 / PixPin 截图一键插图**：自动存图到 `figures/` 并插入 `#incfig`（按 `Tab` 改图名） |
| **`Alt+U`** / `Ctrl+Alt+G` | **二次改图**：光标在 `#incfig` 行上直接开该图，否则弹窗选图 |
| **`Alt+R`** | **课后待补一键跳转**：扫描全课程 `#doubt` / `#proof-todo` / 未解 `#exercise`，回车直达文件与行号 |
| **`？？` / `??`** 或 `dbt`/`ptd`/`exr`/`solx` | 课堂 1 秒插入存疑、证明待补、带标签习题与关联解答 |
| **`Ctrl+Alt+B` / `S` / `E` / `C`** | 浏览器预览 / 同步光标 / 导出 PDF / 裁去最近 SVG 空白边距 |
