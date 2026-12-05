#import "/templates/lib.typ": *

#lecture-header(2, "2026-09-10", "函数极限、连续性与线性算子")

= 函数极限、连续性与线性算子

本讲结合几何图示与跨章引用（例如上一讲的 #cref(<thm:supremum>, fallback: "确界原理") 与 #cref(<lem:monotone>, fallback: "单调有界准则")），演示长篇中文数学笔记中的插图、矩阵、分段函数与三线表排版。

== 函数极限的 $eps$-$delta$ 定义

#definition(title: "函数极限")[
  设函数 $f$ 在点 $x_0$ 的某去心邻域 $U^circle.small (x_0, delta_0)$ 内有定义。若存在常数 $L in RR$，使得
  $ forall eps > 0, quad exists delta in (0, delta_0) st 0 < abs(x - x_0) < delta implies abs(f(x) - L) < eps, $
  则称 $f(x)$ 当 $x to x_0$ 时以 $L$ 为极限，记为 $lim_(x -> x_0) f(x) = L$。
] <def:func-limit>

#incfig(image("../figures/epsilon-delta.svg", width: 76%), caption: [函数极限的 $eps$-$delta$ 邻域几何示意图（由 `fig_helper.py` 规范化管理）]) <fig:eps-delta>

如 @fig:eps-delta 所示，无论预先给定多窄的水平带 $(L - eps, L + eps)$，总能在 $x_0$ 周围找到足够小的竖直去心邻域，使曲线全部落入矩形区域内部。

== 矩阵算子、分段函数与典型例题

#proposition(title: "连续函数与闭区间有界性")[
  若 $f in C([a, b])$，则 $f$ 在 $[a, b]$ 上有界，且必能取到最大值与最小值。该结论的证明可直接依赖上一讲的 #cref(<thm:supremum>, fallback: "确界原理")（全量编译时跨章编号应精确显示为 `定理 1.2`）。
] <prop:weierstrass>

#example(title: "分段函数与线性变换矩阵")[
  考虑分段定义函数与二维旋转矩阵算子：
  $
    g(x) = cases(
      (sin x) / x & quad "若" space x != 0,
      1 & quad "若" space x = 0,
    )
    qand
    R(theta) = mat(delim: "(", cos theta, -sin theta; sin theta, cos theta).
  $
  对于任意向量 $u, v in RR^2$，易验证该变换保持欧氏内积 $inner(R(theta) u, R(theta) v) = inner(u, v)$ 与范数 $norm(R(theta) u) = norm(u)$，并满足
  $ integral_0^(2 pi) norm(R(theta) u)^2 dd theta = 2 pi norm(u)^2. $ <eq:rot-norm>
]

#solution[
  直接计算 $R(theta)^top R(theta) = I_2$，可知 $R(theta)$ 为正交矩阵，故保内积、保范数及 @eq:rot-norm 均成立；同时由重要极限 $lim_(x -> 0) (sin x) / x = 1$ 可知 $g$ 在 $RR$ 上处处连续。相关经典论述可参见 @rudin1976 与 @stein2005。
]

== 常用实数完备性等价命题速查

#figure(
  table(
    columns: (auto, auto, 1fr),
    [等价命题], [核心条件], [典型应用场景],
    [确界原理（#cref(<thm:supremum>, fallback: "前讲定理")）], [非空有界子集], [构造极限值、上/下极限定义],
    [单调有界定理（#cref(<lem:monotone>, fallback: "前讲引理")）], [单调 + 有界], [递推数列收敛性证明],
    [Cauchy 收敛准则], [$abs(a_m - a_n) < eps$], [无需预知极限值的完备空间论证],
    [Heine-Borel 覆盖定理], [闭区间 + 开覆盖], [证明一致连续与 @prop:weierstrass],
  ),
  caption: [实数完备性核心等价定理对照表],
  supplement: [表],
) <tab:completeness>

通过 @tab:completeness、@fig:eps-delta、@eq:rot-norm 以及文末参考文献 @rudin1976，即可演示完整的中文定理、图表、编号公式与国标文献交叉引用效果。
