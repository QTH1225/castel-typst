// test/demo-course 总讲义入口
// 全量编译：typst compile --root . test/demo-course/master.typ test/output/demo-course-all.pdf
// 仅编最近 1 讲：typst compile --root . --input mode=recent --input recent=1 test/demo-course/master.typ test/output/demo-course-recent.pdf

#import "/templates/lib.typ": *

#let info = yaml("info.yaml")

#show: note-setup.with(
  title: info.at("title"),
  short-title: info.at("short_title"),
  author: info.at("author"),
  instructor: info.at("instructor"),
  semester: info.at("semester"),
)

// BEGIN LECTURES (auto-managed by castel_notes.py)
#let lecture-files = (
  "lectures/lec_01.typ",
  "lectures/lec_02.typ",
)
// END LECTURES

#let mode = sys.inputs.at("mode", default: "all")
#let recent-n = int(sys.inputs.at("recent", default: str(info.at("recent_lectures", default: 1))))

#let selected-lectures = if mode == "recent" and lecture-files.len() > recent-n {
  lecture-files.slice(lecture-files.len() - recent-n)
} else {
  lecture-files
}

#for lec in selected-lectures {
  include lec
}

// 课后整理汇总页（`--input draft=false` 时自动隐藏）
#review-summary(show-when-empty: false)
