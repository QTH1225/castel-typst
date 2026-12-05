// castel-typst 矢量插图辅助（对应 Castel 的 \incfig 命令）

/// 插入 SVG / PDF / PNG 矢量或位图插图
///
/// 用法 1（推荐：直接传入 `image(...)`，按当前讲义文件解析相对路径，同时享受 Tinymist 路径补全与悬停预览）：
///   #incfig(image("../figures/epsilon-delta.svg", width: 76%), caption: [函数极限几何意义]) <fig:eps-delta>
///
/// 用法 2（传入相对仓库根目录的 `/` 绝对路径字符串）：
///   #incfig("/test/demo-course/figures/epsilon-delta.svg", caption: [函数极限几何意义], width: 76%) <fig:eps-delta>
#let incfig(
  body,
  caption: none,
  width: 78%,
) = {
  let content = if type(body) == str {
    image(body, width: width)
  } else {
    body
  }
  figure(
    content,
    caption: if caption != none {
      text(size: 9.2pt, fill: rgb("#475569"))[#caption]
    } else {
      none
    },
    supplement: [图],
  )
}

/// 并排双图布局
#let side-by-side(
  left,
  right,
  caption: none,
  gutter: 1.2em,
) = figure(
  grid(
    columns: (1fr, 1fr),
    gutter: gutter,
    align: center + horizon,
    left,
    right,
  ),
  caption: if caption != none {
    text(size: 9.2pt, fill: rgb("#475569"))[#caption]
  } else {
    none
  },
  supplement: [图],
)
