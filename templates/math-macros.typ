// castel-typst 高频数学记号与算子宏（兼容 Gilles Castel 常用数学习惯）

// 常见数域与黑板粗体（Typst 已内置 NN/ZZ/QQ/RR/CC，这里补充常用记号）
#let FF = $bb(F)$
#let KK = $bb(K)$
#let EE = $bb(E)$
#let PP = $bb(P)$
#let One = $bb(1)$

// 花体与手写体快捷方式
#let cA = $cal(A)$
#let cB = $cal(B)$
#let cC = $cal(C)$
#let cF = $cal(F)$
#let cH = $cal(H)$
#let cL = $cal(L)$
#let cM = $cal(M)$
#let cO = $cal(O)$
#let cP = $cal(P)$
#let cS = $cal(S)$
#let cT = $cal(T)$

// 常用正体算子
#let supp = math.op("supp")
#let sgn = math.op("sgn")
#let rank = math.op("rank")
#let tr = math.op("tr")
#let diag = math.op("diag")
#let Span = math.op("span")
#let Ker = math.op("Ker")
#let Img = math.op("Im")
#let dom = math.op("dom")
#let cod = math.op("cod")
#let diam = math.op("diam")
#let dist = math.op("dist")
#let id = math.op("id")
#let Var = math.op("Var")
#let Cov = math.op("Cov")
#let argmax = math.op("arg max", limits: true)
#let argmin = math.op("arg min", limits: true)
#let esssup = math.op("ess sup", limits: true)
#let limsup = math.op("lim sup", limits: true)
#let liminf = math.op("lim inf", limits: true)

// 微分与导数（注意：Typst 数学模式内引用单字母函数参数必须加 `#` 前缀）
#let dd = math.dif
#let dv(f, x) = $(dif #f) / (dif #x)$
#let pdv(f, x) = $(partial #f) / (partial #x)$
#let grad = $nabla$
#let lap = $Delta$

// 定界符与集合构造
#let abs(x) = $lr(|#x|)$
#let norm(x) = $lr(||#x||)$
#let inner(x, y) = $lr(⟨ #x, #y ⟩)$
#let floor(x) = $lr(⌊ #x ⌋)$
#let ceil(x) = $lr(⌈ #x ⌉)$
#let setb(x, cond) = $lr(\{ #x mid(|) #cond \})$
#let eval(expr, a, b) = $lr(#expr|)_#a^#b$

// 常用关系与缩写
#let eps = $epsilon.alt$
#let to = $arrow.r$
#let mapsto = $arrow.r.bar$
#let wkto = $arrow.r.hook$
#let iff = $arrow.l.r.double$
#let implies = $arrow.r.double$
#let st = $quad "s.t." quad$
#let qand = $quad "且" quad$
#let qor = $quad "或" quad$
