// castel-typst 中文数学笔记排版底座（兼容 Typst 0.13+，零外部网络依赖）
#import "theorems.typ": theorem-rules

// 默认字体回退链（采用 Typst 内置学术字体 + 跨平台开源 Noto/思源中文字体，避免缺失字体警告）
// 若本机未安装 Noto/思源字体，可在 note-setup.with(serif-fonts: (...), sans-fonts: (...)) 中覆写，
// 例如 Windows 可改为 ("New Computer Modern", "SimSun")，macOS 可改为 ("New Computer Modern", "Songti SC")。
#let default-serif-fonts = (
  "New Computer Modern",
  "Libertinus Serif",
  "Source Han Serif",
  "Noto Serif CJK SC",
)

#let default-sans-fonts = (
  "Noto Sans CJK SC",
  "Source Han Sans",
)

#let default-mono-fonts = (
  "DejaVu Sans Mono",
  "Noto Sans Mono CJK SC",
)

#let default-math-fonts = (
  "New Computer Modern Math",
)

/// 课程封面 / 标题块（复刻 Castel 简洁学术风格，适配中文排版）
#let course-cover(
  title: "数学讲义",
  subtitle: none,
  author: none,
  instructor: none,
  semester: none,
  show-outline: true,
) = {
  align(center)[
    #v(0.8em)
    #text(font: default-sans-fonts, size: 20pt, weight: "bold", fill: rgb("#1e293b"))[#title]
    #if subtitle != none [
      #v(0.25em)
      #text(size: 11.5pt, fill: rgb("#475569"))[#subtitle]
    ]
    #v(0.55em)
    #let meta-items = ()
    #if author != none { meta-items.push([作者：#author]) }
    #if instructor != none { meta-items.push([授课教师：#instructor]) }
    #if semester != none { meta-items.push([学期：#semester]) }
    #if meta-items.len() > 0 [
      #text(size: 9.8pt, fill: rgb("#64748b"))[#meta-items.join([　|　])]
    ]
    #v(0.6em)
    #line(length: 100%, stroke: 0.7pt + rgb("#cbd5e1"))
  ]

  if show-outline [
    #v(0.5em)
    #outline(title: [目录], depth: 2, indent: 1.5em)
    #v(0.8em)
    #line(length: 100%, stroke: 0.4pt + rgb("#e2e8f0"))
    #v(0.6em)
  ]
}

/// 讲次分隔标记（对应 Castel LaTeX 工作流中的 \lecture{N}{date}{topic}）
#let lecture-header(number, date, topic) = {
  v(0.8em)
  block(
    width: 100%,
    sticky: true,
    below: 0.6em,
    inset: (x: 0.8em, y: 0.45em),
    fill: rgb("#f8fafc"),
    stroke: (left: 3pt + rgb("#0f172a"), bottom: 0.5pt + rgb("#cbd5e1")),
    radius: (right: 2pt),
  )[
    #set par(first-line-indent: 0pt)
    #grid(
      columns: (auto, 1fr, auto),
      gutter: 0.8em,
      align: horizon,
      text(font: default-sans-fonts, size: 9.5pt, weight: "bold", fill: rgb("#0f172a"))[
        第 #number 讲
      ],
      text(font: default-sans-fonts, size: 10pt, weight: "semibold", fill: rgb("#334155"))[
        #topic
      ],
      text(size: 8.8pt, fill: rgb("#64748b"))[#date],
    )
  ]
}

/// 主文档配置函数：通过 `#show: note-setup.with(...)` 应用
#let note-setup(
  title: "课程笔记",
  short-title: none,
  author: none,
  instructor: none,
  semester: none,
  paper: "a4",
  font-size: 10.5pt,
  indent: true,
  show-cover: true,
  show-outline: true,
  serif-fonts: default-serif-fonts,
  sans-fonts: default-sans-fonts,
  mono-fonts: default-mono-fonts,
  math-fonts: default-math-fonts,
  body,
) = {
  let header-title = if short-title != none { short-title } else { title }

  set document(
    title: title,
    author: if author != none { author } else { "" },
  )

  set page(
    paper: paper,
    margin: (x: 2.2cm, top: 2.3cm, bottom: 2.2cm),
    header: context {
      let page-num = counter(page).get().first()
      if page-num > 1 {
        let headings = query(selector(heading.where(level: 1)).before(here()))
        let current-sec = if headings.len() > 0 { headings.last().body } else []
        set text(size: 8.5pt, fill: rgb("#64748b"))
        grid(
          columns: (1fr, 1fr),
          align(left)[#header-title],
          align(right)[#current-sec],
        )
        v(-0.55em)
        line(length: 100%, stroke: 0.4pt + rgb("#cbd5e1"))
      }
    },
    footer: context {
      set align(center)
      set text(size: 8.5pt, fill: rgb("#64748b"))
      let cur = counter(page).get().first()
      let total = counter(page).final().first()
      [第 #cur 页 / 共 #total 页]
    },
  )

  // 中英文基础字体与标点
  set text(
    font: serif-fonts,
    size: font-size,
    lang: "zh",
    region: "cn",
    fill: rgb("#111827"),
  )

  // 数学字体与编号（支持 @eq:xxx 渲染为中文“式 (1)”）
  show math.equation: set text(font: math-fonts)
  set math.equation(numbering: "(1)", supplement: [式])
  show math.equation.where(block: true): set block(spacing: 0.9em)

  // 文献引用默认样式（论文写作只需文末一行 `#bibliography("refs.bib")` 即得国标 GB/T 7714 格式）
  set bibliography(title: [参考文献], style: "gb-7714-2015-numeric")
  show bibliography: set par(first-line-indent: 0pt)

  // 段落排版：Typst 0.13 原生中文全段首行缩进
  set par(
    justify: true,
    leading: 0.8em,
    spacing: 0.9em,
    first-line-indent: if indent { (amount: 2em, all: true) } else { 0pt },
  )

  // 标题层级样式（防止标题孤立在页底）
  set heading(numbering: "1.1")
  show heading: set block(sticky: true)
  show heading.where(level: 1): it => {
    v(1.1em, weak: true)
    set text(font: sans-fonts, size: 14pt, weight: "bold", fill: rgb("#0f172a"))
    set par(first-line-indent: 0pt)
    it
    v(0.45em, weak: true)
  }
  show heading.where(level: 2): it => {
    v(0.85em, weak: true)
    set text(font: sans-fonts, size: 12pt, weight: "bold", fill: rgb("#1e293b"))
    set par(first-line-indent: 0pt)
    it
    v(0.35em, weak: true)
  }
  show heading.where(level: 3): it => {
    v(0.65em, weak: true)
    set text(font: sans-fonts, size: 10.8pt, weight: "semibold", fill: rgb("#334155"))
    set par(first-line-indent: 0pt)
    it
    v(0.25em, weak: true)
  }

  // 列表与代码块样式
  set list(indent: 1.2em, body-indent: 0.5em)
  set enum(indent: 1.2em, body-indent: 0.5em)
  show raw: set text(font: mono-fonts, size: 9.2pt)
  show raw.where(block: true): it => block(
    width: 100%,
    fill: rgb("#f8fafc"),
    stroke: 0.5pt + rgb("#e2e8f0"),
    radius: 3pt,
    inset: 0.75em,
    {
      set par(first-line-indent: 0pt, leading: 0.65em)
      it
    },
  )

  // 表格样式（三线表学术风格，表题按中文学术规范置顶）
  set table(
    stroke: (_, y) => (
      top: if y == 0 { 1pt + rgb("#334155") } else if y == 1 { 0.6pt + rgb("#64748b") } else { none },
      bottom: 0.6pt + rgb("#94a3b8"),
    ),
    inset: (x: 0.7em, y: 0.45em),
    align: center + horizon,
  )
  show table.cell.where(y: 0): set text(weight: "bold")
  show figure.where(kind: table): set figure.caption(position: top)

  // 链接与引用高亮
  show link: set text(fill: rgb("#1d4ed8"))
  show ref: set text(fill: rgb("#1d4ed8"))

  // 启用原生定理计数与交叉引用规则
  show: theorem-rules

  if show-cover {
    course-cover(
      title: title,
      author: author,
      instructor: instructor,
      semester: semester,
      show-outline: show-outline,
    )
  }

  body
}
