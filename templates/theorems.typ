// castel-typst 原生中文数学定理环境（纯 Typst 0.13 实现，支持 @label 自动编号交叉引用）

#let _thm-kind = "castel-thm"

/// 按章节格式化定理编号（例如 1.1、2.3；若无一级标题则退化为 1、2）
#let _format-thm-num(loc) = {
  let h = counter(heading).at(loc)
  let n = counter(figure.where(kind: _thm-kind)).at(loc).first()
  if h.len() > 0 and h.first() > 0 {
    str(h.first()) + "." + str(n)
  } else {
    str(n)
  }
}

/// 在主模板中通过 `#show: theorem-rules` 启用
#let theorem-rules(body) = {
  // 每次进入新的一级标题时重置定理编号
  show heading.where(level: 1): it => {
    counter(figure.where(kind: _thm-kind)).update(0)
    it
  }

  // 允许跨页断行，左对齐，不干扰正文居中图片样式
  show figure.where(kind: _thm-kind): it => {
    set align(start)
    set block(breakable: true, spacing: 0.85em)
    it.body
  }

  // 自定义 @label 交叉引用：跨章引用也能精确显示目标定理的“章节.序号”
  show ref: it => {
    let el = it.element
    if el != none and el.func() == figure and el.kind == _thm-kind {
      let loc = el.location()
      let num = _format-thm-num(loc)
      link(loc)[#el.supplement #num]
    } else {
      it
    }
  }

  body
}

/// 内部通用编号盒子构造器
#let _numbered-box(
  supplement,
  accent-color,
  title: none,
  body,
) = figure(
  kind: _thm-kind,
  supplement: supplement,
  outlined: false,
  caption: none,
  block(
    width: 100%,
    breakable: true,
    fill: accent-color.lighten(93%),
    stroke: (
      left: 2.5pt + accent-color,
      top: 0.4pt + accent-color.lighten(75%),
      right: 0.4pt + accent-color.lighten(75%),
      bottom: 0.4pt + accent-color.lighten(75%),
    ),
    radius: (right: 3pt),
    inset: (x: 0.95em, y: 0.7em),
    {
      set par(first-line-indent: 0pt)
      text(weight: "bold", fill: accent-color.darken(18%))[
        #supplement #context _format-thm-num(here())#if title != none [（#title）]
      ]
      h(0.45em)
      body
    },
  ),
)

/// 定义（绿）
#let definition(title: none, body) = _numbered-box([定义], rgb("#15803d"), title: title, body)

/// 定理（蓝）
#let theorem(title: none, body) = _numbered-box([定理], rgb("#1d4ed8"), title: title, body)

/// 引理（青蓝）
#let lemma(title: none, body) = _numbered-box([引理], rgb("#0369a1"), title: title, body)

/// 命题（靛蓝）
#let proposition(title: none, body) = _numbered-box([命题], rgb("#4338ca"), title: title, body)

/// 推论（紫）
#let corollary(title: none, body) = _numbered-box([推论], rgb("#7e22ce"), title: title, body)

/// 例题（琥珀）
#let example(title: none, body) = _numbered-box([例], rgb("#b45309"), title: title, body)

/// 习题（灰蓝）
#let exercise(title: none, body) = _numbered-box([习题], rgb("#334155"), title: title, body)

/// 注记（无编号，轻量提醒块）
#let remark(title: none, body) = block(
  width: 100%,
  breakable: true,
  fill: rgb("#f8fafc"),
  stroke: (left: 2pt + rgb("#64748b")),
  inset: (x: 0.9em, y: 0.55em),
  {
    set par(first-line-indent: 0pt)
    text(weight: "bold", fill: rgb("#475569"))[
      注#if title != none [（#title）]：
    ]
    body
  },
)

/// 证明环境（带右对齐 QED 方框）
#let proof(title: none, qed: $square$, body) = block(
  width: 100%,
  breakable: true,
  above: 0.55em,
  below: 0.9em,
  inset: (left: 0.2em),
  {
    set par(first-line-indent: 0pt)
    text(weight: "bold", fill: rgb("#1e293b"))[
      证明#if title != none [（#title）]：
    ]
    h(0.2em)
    body
    h(1fr)
    box(qed)
  },
)

/// 安全跨讲引用：
/// - 全量编译（目标标签存在）时，自动渲染为可点击的精确编号（如 `定理 1.2`）；
/// - 在 `mode=recent` 增量编译且目标讲次被裁剪时，优雅降级为灰色提示而不中断编译。
#let cref(target, fallback: none) = context {
  let found = query(target)
  if found.len() > 0 {
    ref(target)
  } else if fallback != none {
    text(fill: rgb("#64748b"))[#fallback（见前讲）]
  } else {
    text(fill: rgb("#64748b"))[[#str(target)]]
  }
}

/// 解答环境（支持通过 `ex: <ex:2.1>` 或 `ex: "ex:2.1"` 关联对应习题，自动从待解清单中销号）
#let solution(title: none, ex: none, body) = block(
  width: 100%,
  breakable: true,
  above: 0.55em,
  below: 0.9em,
  inset: (left: 0.2em),
  {
    let ex-key = if ex == none {
      none
    } else if type(ex) == label {
      str(ex)
    } else {
      str(ex)
    }
    if ex-key != none {
      [#metadata((ex: ex-key)) <castel-solution-item>]
    }
    set par(first-line-indent: 0pt)
    text(weight: "bold", fill: rgb("#0f766e"))[
      解#if ex != none {
        let lbl = if type(ex) == label { ex } else { label(str(ex)) }
        [（对应 #cref(lbl, fallback: ex-key)）]
      } else if title != none {
        [（#title）]
      }：
    ]
    h(0.2em)
    body
  },
)
