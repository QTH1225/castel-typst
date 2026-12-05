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

// 课后整理汇总页：自动汇总全课程的 #doubt、#proof-todo 与未配对解答的 #exercise
// 导出干净终稿时传入 `--input draft=false` 即可自动隐藏所有草稿框与汇总页
#review-summary(show-when-empty: false)
