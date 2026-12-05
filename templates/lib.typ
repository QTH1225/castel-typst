// castel-typst 统一入口模块
// 在讲义或 master.typ 中只需一行导入：
//   #import "/templates/lib.typ": *

#import "preamble.typ": note-setup, lecture-header, course-cover
#import "theorems.typ": (
  theorem-rules,
  theorem,
  definition,
  lemma,
  proposition,
  corollary,
  example,
  remark,
  proof,
  exercise,
  solution,
  cref,
)
#import "math-macros.typ": *
#import "figures.typ": incfig, side-by-side
#import "review.typ": doubt, proof-todo, review-summary, is-draft-mode
