// castel-typst 课堂速记标记与课后整理汇总模块
// 兼容 Typst 0.13 与 Typst 0.14（Tinymist 0.15），零第三方包依赖。
//
// 课堂上 1 秒留坑：
//   #doubt[这一步积分与极限为何可交换？]
//   #proof-todo[用有限覆盖定理补全有界性证明]
//   #exercise(title: "一致连续")[...] <ex:2.1>
//   #solution(ex: <ex:2.1>)[...]
//
// 课后一键汇总：
//   #review-summary()
//
// 导出干净终稿（自动隐藏草稿标记与汇总页）：
//   typst compile --root . --input draft=false master.typ

#let is-draft-mode() = sys.inputs.at("draft", default: "true") != "false"

#let _chapter-name-at(loc) = {
  let hs = query(selector(heading.where(level: 1)).before(loc))
  if hs.len() > 0 {
    hs.last().body
  } else {
    [未分章]
  }
}

#let _exercise-num-at(loc) = {
  let h = counter(heading).at(loc)
  let n = counter(figure.where(kind: "castel-thm")).at(loc).first()
  if h.len() > 0 and h.first() > 0 {
    str(h.first()) + "." + str(n)
  } else {
    str(n)
  }
}

/// 课堂存疑 / 没听懂标记（琥珀色，draft=false 时自动隐藏）
#let doubt(topic: none, resolved: false, body) = {
  if not resolved and is-draft-mode() {
    block(
      width: 100%,
      breakable: true,
      fill: rgb("#fffbeb"),
      stroke: (
        left: 2.5pt + rgb("#d97706"),
        top: 0.4pt + rgb("#fde68a"),
        right: 0.4pt + rgb("#fde68a"),
        bottom: 0.4pt + rgb("#fde68a"),
      ),
      radius: (right: 3pt),
      inset: (x: 0.85em, y: 0.55em),
      {
        [#metadata((kind: "doubt", topic: topic, body: body)) <castel-review-item>]
        set par(first-line-indent: 0pt)
        text(weight: "bold", fill: rgb("#b45309"))[
          [存疑]#if topic != none [（#topic）]：
        ]
        body
      },
    )
  }
}

/// 证明待补 / 推导留白标记（靛蓝色，draft=false 时自动隐藏）
#let proof-todo(topic: none, resolved: false, body) = {
  if not resolved and is-draft-mode() {
    block(
      width: 100%,
      breakable: true,
      fill: rgb("#eff6ff"),
      stroke: (
        left: 2.5pt + rgb("#2563eb"),
        top: 0.4pt + rgb("#bfdbfe"),
        right: 0.4pt + rgb("#bfdbfe"),
        bottom: 0.4pt + rgb("#bfdbfe"),
      ),
      radius: (right: 3pt),
      inset: (x: 0.85em, y: 0.55em),
      {
        [#metadata((kind: "proof-todo", topic: topic, body: body)) <castel-review-item>]
        set par(first-line-indent: 0pt)
        text(weight: "bold", fill: rgb("#1d4ed8"))[
          [证明待补]#if topic != none [（#topic）]：
        ]
        body
      },
    )
  }
}

/// 课后自动整理与待补清单（基于 Typst 原生 query()，点击页码可直达原位置）
#let review-summary(title: "课后整理与待补清单", show-when-empty: true) = {
  if is-draft-mode() {
    context {
      let items = query(<castel-review-item>)
      let doubts = items.filter(it => it.value.kind == "doubt")
      let todos = items.filter(it => it.value.kind == "proof-todo")

      let solved-keys = query(<castel-solution-item>).map(it => it.value.ex)
      let all-exercises = query(figure.where(kind: "castel-thm")).filter(
        fig => fig.supplement == [习题] and fig.has("label")
      )
      let unsolved-exercises = all-exercises.filter(
        fig => str(fig.label) not in solved-keys
      )

      let total = doubts.len() + todos.len() + unsolved-exercises.len()
      if total == 0 and not show-when-empty {
        return
      }

      pagebreak(weak: true)
      heading(level: 1, numbering: none, outlined: true)[#title]

      if total == 0 {
        block(
          width: 100%,
          fill: rgb("#f0fdf4"),
          stroke: (left: 2.5pt + rgb("#16a34a")),
          inset: (x: 0.9em, y: 0.7em),
          {
            set par(first-line-indent: 0pt)
            text(weight: "bold", fill: rgb("#15803d"))[
              本课程当前暂无未处理的课堂存疑、待补证明或未解习题。
            ]
          },
        )
      } else {
        set par(first-line-indent: 0pt)
        text(size: 9.5pt, fill: rgb("#475569"))[
          共检出 #doubts.len() 条课堂存疑、#todos.len() 条待补证明、#unsolved-exercises.len() 道未配对解答的标记习题（导出终稿时传入 `--input draft=false` 可自动隐藏本页与草稿框）。
        ]
        v(0.5em)

        if doubts.len() > 0 {
          heading(level: 2, numbering: none, outlined: false)[一、课堂存疑（#doubts.len()）]
          table(
            columns: (auto, auto, 1fr, auto),
            [序号], [所属章节], [存疑内容], [定位],
            ..doubts.enumerate().map(((idx, item)) => {
              let loc = item.location()
              let topic-prefix = if item.value.topic != none {
                [*#item.value.topic*：]
              } else {
                []
              }
              (
                [#(idx + 1)],
                _chapter-name-at(loc),
                [#topic-prefix#item.value.body],
                link(loc)[第 #loc.page() 页],
              )
            }).flatten(),
          )
        }

        if todos.len() > 0 {
          heading(level: 2, numbering: none, outlined: false)[二、证明与推导待补（#todos.len()）]
          table(
            columns: (auto, auto, 1fr, auto),
            [序号], [所属章节], [待补内容], [定位],
            ..todos.enumerate().map(((idx, item)) => {
              let loc = item.location()
              let topic-prefix = if item.value.topic != none {
                [*#item.value.topic*：]
              } else {
                []
              }
              (
                [#(idx + 1)],
                _chapter-name-at(loc),
                [#topic-prefix#item.value.body],
                link(loc)[第 #loc.page() 页],
              )
            }).flatten(),
          )
        }

        if unsolved-exercises.len() > 0 {
          heading(level: 2, numbering: none, outlined: false)[三、尚未配对解答的习题（#unsolved-exercises.len()）]
          table(
            columns: (auto, auto, auto, auto),
            [习题编号], [标签], [所属章节], [定位],
            ..unsolved-exercises.map(fig => {
              let loc = fig.location()
              let num = _exercise-num-at(loc)
              (
                [习题 #num],
                raw("<" + str(fig.label) + ">"),
                _chapter-name-at(loc),
                link(loc)[第 #loc.page() 页],
              )
            }).flatten(),
          )
        }
      }
    }
  }
}
