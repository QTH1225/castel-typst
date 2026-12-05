#import "/templates/lib.typ": *

#lecture-header(1, "2026-09-07", "实数完备性与确界原理")

= 实数完备性与确界原理

在经典分析中，有理数域 $QQ$ 存在“空隙”（例如方程 $x^2 = 2$ 在 $QQ$ 中无解）。为了严格建立微积分与测度论，必须引入实数系 $RR$ 的完备性公理。

#definition(title: "上确界与下确界")[
  设非空集合 $E subset.eq RR$ 有上界。若实数 $beta in RR$ 满足以下两条性质：
  1. 对任意 $x in E$，均有 $x <= beta$（即 $beta$ 是 $E$ 的上界）；
  2. 对任意 $eps > 0$，存在 $x_0 in E$，使得 $x_0 > beta - eps$（即 $beta$ 是最小上界）。

  则称 $beta$ 为集合 $E$ 的*上确界*，记作 $beta = sup E$。类似地可定义下确界 $inf E$。
] <def:supremum>

#theorem(title: "确界原理")[
  实数集 $RR$ 中任意非空有上界的子集必有上确界；任意非空有下界的子集必有下确界。
] <thm:supremum>

由 @thm:supremum 与 @def:supremum 可以直接推出单调有界收敛定理，它是构造数列极限最核心的工具之一。

#lemma(title: "单调有界准则")[
  若实数列 ${a_n}_(n=1)^infinity$ 单调递增且有上界，则该数列必收敛，且
  $ lim_(n -> infinity) a_n = sup setb(a_n, n in NN). $
] <lem:monotone>

#proof[
  记 $E = setb(a_n, n in NN)$。由假设，$E$ 非空且有上界，根据 @thm:supremum 存在上确界 $L = sup E in RR$。

  任取 $eps > 0$，由 @def:supremum 的第二条性质，存在 $N in NN$ 使得 $a_N > L - eps$。又因数列单调递增，当 $n >= N$ 时均有
  $ L - eps < a_N <= a_n <= L < L + eps, $
  即 $abs(a_n - L) < eps$。因此 $lim_(n -> infinity) a_n = L$。
]

#remark(title: "与 Castel 工作流的中文混排对照")[
  在本段中文笔记中，高频穿插了 $eps > 0$、$x_0 in E$、$abs(a_n - L) < eps$ 等行内公式。借助 `castel-typst` 的数学区输入法自动切换机制，输入中文时按 `Ctrl+m` 或 `￥` 即可瞬切英文并触发 `;e` → `eps`、`a1` → `a_1` 等自动补全，跳出 `$...$` 后自动切回中文继续书写。
]
