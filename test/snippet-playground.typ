// castel-typst Snippet 与画图练习场（打开后按 Ctrl+Alt+P 开启右侧实时预览）
// 编译测试：typst compile --root . test/snippet-playground.typ test/output/snippet-playground.pdf

#import "/templates/lib.typ": *

#show: note-setup.with(
  title: "Castel-Typst 中文公式与画图练习场",
  short-title: "Snippet 练习场",
  author: "castel-typst",
  show-outline: false,
)

= 快速上手练习区

在 VS Code 中打开本文件后，按 `Alt+P`（或 `Ctrl+Alt+P`）开启右侧实时预览，在下方“自由试玩区”亲手测试三模态输入法切换、Smart Tab 跳出、截图插图（`Alt+I`）、Inkscape 画图（`Alt+D`）与 `@` 交叉引用。

#table(
  columns: (auto, auto, auto, 1fr),
  [场景], [你的触发键], [展开结果], [编译渲染效果],
  [进公式 / 升级行间], [`Ctrl+m` 一次 / 两次 或 `￥`], [`$|$` → `$\n  |\n$`（自动切英文）], [设 $x in RR$ 满足条件],
  [希腊字母],
  [`aa`, `bb`, `dd`, `@e`, `:e`, `@t`, `@l`, `ome`],
  [`alpha`, `beta`, `delta`, `epsilon`, `eps`, `theta`, `lambda`, `omega`],
  [$alpha, beta, delta, epsilon, eps, theta, lambda, omega$],

  [幂次与下标],
  [`x1`, `xii`, `npp`, `sr`, `rd`, `invs`],
  [`x_1`, `x_i`, `_(n+1)`, `^2`, `^(|)`, `^(-1)`],
  [$x_1^2 + x_i^(-1) + a_(n+1)$],

  [加粗与后缀],
  [`x,.`, `xbar`, `yhat`, `vvec`, `xdot`],
  [`bold(x)`, `overline(x)`, `hat(y)`, `arrow(v)`, `dot(x)`],
  [$bold(x), overline(x), hat(y), arrow(v), dot(x)$],

  [导数与积分],
  [`pa2`, `ddt`, `oinf`, `dint`],
  [二阶偏导、常导、无穷/定积分],
  [$pdv(f, x)$, $integral_0^infinity e^(-x) dd x$],

  [矩阵与量子],
  [`pmat`, `case`, `bra`, `ket`, `iden3`],
  [矩阵、分段函数、狄拉克符号、单位阵],
  [$lr(⟨ psi | phi.alt ⟩)$, $norm(v)$],

  [快速插图], [`Alt+I` 截图 / `Alt+D` 画图], [存图并插入 `#incfig`], [插完按 `Tab` 选中整段图名改名，再按 `Tab` 跳下一行],
  [交叉/文献引用], [正文敲 `@` / 行首 `eq`、`tbl`、`bib`], [自动切英文并触发 Tinymist 补全], [自动渲染 `式 (1)`、`定理 1.1`、`图 1`、`表 1` 与国标 `[1]`],
)

= 自由试玩区（请直接在这里敲）

// 在下方空行试试：
// 1. 按一次 Ctrl+m 写行内公式（例如 sqrt(x1 + sr)），连按 Tab 跳出括号和闭合 $ 并恢复中文
// 2. 连按两次 Ctrl+m 升级为行间公式块，试敲 aa、@e、x,.、pa2、oinf、iden3，按 Tab 跳出
// 3. 截图（如 PixPin Ctrl+~）后空行按 Alt+I 一键插图，按 Tab 选中整段图名改中文，再按 Tab 换行
// 4. 空行按 Alt+D 打开 Inkscape，画完 Ctrl+S -> Ctrl+W 回编辑器，按 Tab 改中文图名
// 5. 空行敲 eq + Tab 插入编号公式，正文敲 @ 瞬间切英文并弹出标签/文献补全列表！


= 综合公式自检

$
  EE[X] = integral_(-infinity)^(infinity) x f_X (x) dd x,
  quad
  Var(X) = EE[(X - mu)^2],
  quad
  norm(f)_(L^p (Omega)) = (integral_Omega abs(f(x))^p dd mu(x))^(1/p).
$ <eq:playground-norm>

$
  A = mat(delim: "[", a_(11), a_(12), dots.c, a_(1n); a_(21), a_(22), dots.c, a_(2n); dots.v, dots.v, dots.down, dots.v; a_(m 1), a_(m 2), dots.c, a_(m n)) in RR^(m times n),
  quad
  rank(A) + dim Ker(A) = n.
$

#theorem(title: "测试自检结论")[
  若本页与 `test/demo-course/master.typ` 均以零错误、零警告完成编译，说明你的本地 Typst 字体链、中文缩进与原生定理交叉引用已完全就绪。
] <thm:playground-ok>

引用自检：@thm:playground-ok 与 @eq:playground-norm。
