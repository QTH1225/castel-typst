// 课程总讲义入口（由 scripts/castel_notes.py 自动维护讲次列表）
// 编译全部讲次：
//   typst compile --root <repo-root> master.typ
// 仅编译最近 N 讲（复刻 Castel 的增量快速预览模式）：
//   typst compile --root <repo-root> --input mode=recent --input recent=2 master.typ

#import "/templates/lib.typ": *

#let info = yaml("info.yaml")

#show: note-setup.with(
  title: info.at("title", default: "课程笔记"),
  short-title: info.at("short_title", default: none),
  author: info.at("author", default: none),
  instructor: info.at("instructor", default: none),
  semester: info.at("semester", default: none),
)

// BEGIN LECTURES (auto-managed by castel_notes.py)
#let lecture-files = (
  "lectures/lec_01.typ",
)
// END LECTURES

#let mode = sys.inputs.at("mode", default: "all")
#let recent-n = int(sys.inputs.at("recent", default: str(info.at("recent_lectures", default: 2))))

#let selected-lectures = if mode == "recent" and lecture-files.len() > recent-n {
  lecture-files.slice(lecture-files.len() - recent-n)
} else {
  lecture-files
}

#for lec in selected-lectures {
  include lec
}

// 如需论文/讲义参考文献，在同目录放 refs.bib 并取消下方注释即可（默认 GB/T 7714 国标样式）：
// #bibliography("refs.bib")
