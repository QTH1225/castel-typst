# `castel-typst` Snippet 速查表

本表规则已在 **VS Code（`editor/vscode/snippets/typst.hsnips`，174 条）** 与 **Neovim（`editor/nvim/luasnippets/typst.lua`，162 条）** 中保持同步。

---

## 1. 正文区（Text Mode）

| 触发键 | 类型 | 展开结果 | 说明 |
| :--- | :--- | :--- | :--- |
| `Ctrl+m` | 热键 | `$|$` | 中文输入法下不被拦截，进入后自动切英文 |
| `Ctrl+Shift+m` / `Alt+m` | 热键 | `$ ... $` | 多行行间公式块，进入后自动切英文 |
| `￥`（中文 `Shift+4`） | 自动 | `$|$` | 中文拼音下秒进公式并自动切英文 |
| `mk` / `dm` | 自动 | `$|$` / `$ ... $` | 英文下复刻 Castel 原版 |
| `pfig` | 行首 Tab | `#incfig(image("...png"))` | PixPin/剪贴板截图或图片文件一键存入 `figures/` |
| `sfig` | 行首 Tab | `#incfig(image("...svg"))` | 新建标准化 SVG 画布并自动唤起 Inkscape 画图 |
| `fig` | 行首 Tab | `#incfig(image("../figures/..."))` | 手填已有图片路径模板 |
| `thm` `def` `lem` `prop` `cor` `prf` `exm` `rmk` `sol` `lec` | 行首 Tab | 中文定理/证明/例题/讲次环境 | 自动带编号与 `<thm:...>` 交叉引用标签 |

---

## 2. 数学区自动补全（Math Mode，在 `$...$` 内自动生效）

### 希腊字母
- 双字母（词边界）：`aa`→`alpha`、`bb`→`beta`、`cc`→`chi`、`gg`→`gamma`、`GG`→`Gamma`、`dd`→`delta`、`DD`→`Delta`、`ome`→`omega`
- `@` / `:` 前缀：`@e`→`epsilon`、`:e`→`eps`（`epsilon.alt`）、`@z`→`zeta`、`@t`/`@T`→`theta`/`Theta`、`@k`→`kappa`、`@l`/`@L`→`lambda`/`Lambda`、`@m`→`mu`、`@r`→`rho`、`@s`/`@S`→`sigma`/`Sigma`、`@o`/`@O`→`omega`/`Omega`、`@p`→`pi`、`@x`→`xi`、`@f`/`@F`→`phi.alt`/`Phi`、`@y`/`@Y`→`psi`/`Psi`

### 上下标、字体与修饰
- 幂次与逆：`sr`→`^2`、`cb`→`^3`、`rd`→`^(|)`、`invs`→`^(-1)`、`conj`→`^*`、`ee`→`e^(|)`
- 下标与索引：`__`→`_(|)`、`sts`→`_("|")`、`a1`→`a_1`、`a_12`→`a_(12)`、`xii`→`x_i`、`xjj`→`x_j`、`xnn`→`x_n`、`npp`→`_(n+1)`、`ipp`→`_(i+1)`、`jpp`→`_(j+1)`
- 字体与中文：`x,.` / `x.,`→`bold(x)`、`bf`→`bold(|)`、`rm`→`upright(|)`、`mcal`→`cal(|)`、`mbb`→`bb(|)`、`te`(Tab) / `text` / `tt`→`"|"`
- 后缀修饰：`xbar`→`overline(x)`、`xhat`→`hat(x)`、`xdot`→`dot(x)`、`xddot`→`dot.double(x)`、`xvec`→`arrow(x)`、`xtilde`→`tilde(x)`、`xund`→`underline(x)`

### 微积分、符号、量子与矩阵
- 分式/根号：`//`→`(|)/(|)`、`sq`→`sqrt(|)`（支持 VS Code `${VISUAL}` 选中包裹）
- 导数：`par`(Tab)、`pa2`、`pa3`、`paxy`(Tab)、`paxy2`、`dexy`(Tab)、`dexy2`、`ddt`→`(dif)/(dif t)`
- 积分：`int`、`dint`、`oinf`（$0\to\infty$）、`infi`（$-\infty\to\infty$）、`oint`、`iint`、`iiint`
- 符号与集合：`ooo`→`infinity`、`+-`、`-+`、`...`、`<->`、`!>`、`\\\`→`without`、`||`→`mid(|)`、`and`→`sect`、`orr`→`union`、`inn`→`in`、`set`、`=>`、`=<`、`iff`、`===`、`Sq`、`>>`、`<<`、`~~`、`~=`、`prop`、`nabl`/`del`、`xx`、`**`、`para`、`lll`
- 空间与单位矢量：`LL` `HH` `AA` `BB` `II`；`:i` `:j` `:k` `:x` `:y` `:z`
- 物理/量子：`kbt`、`hba`、`dag`、`o+`、`ox`、`bra`、`ket`、`brk`、`outp`
- 矩阵/括号/动态：`pmat` `bmat` `Bmat` `vmat` `Vmat`、`case`、`avg`、`norm`、`mod`、`lr(` `lr[` `lr{` `lr|` `lra`、`tayl`、`iden3`（动态 $N\times N$ 单位矩阵）
