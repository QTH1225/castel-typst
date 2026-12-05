#!/usr/bin/env python3
"""
castel_notes.py — 跨平台课程与讲义管理 CLI（替代 Gilles Castel 的 Linux Rofi 脚本）
纯 Python 标准库实现，兼容 Windows / macOS / Linux。
"""

from __future__ import annotations

import argparse
import datetime as dt
import json
import re
import shutil
import subprocess
import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent
COURSE_TEMPLATE_DIR = REPO_ROOT / "templates" / "course-template"
BEGIN_MARKER = "// BEGIN LECTURES (auto-managed by castel_notes.py)"
END_MARKER = "// END LECTURES"


def _yaml_escape(value: str) -> str:
    return value.replace("\\", "\\\\").replace('"', '\\"')


def _lecture_sort_key(path: Path) -> tuple[int, str]:
    match = re.search(r"(\d+)", path.stem)
    return (int(match.group(1)) if match else 10**9, path.name)


def list_lecture_files(course_dir: Path) -> list[Path]:
    lec_dir = course_dir / "lectures"
    if not lec_dir.exists():
        return []
    return sorted(lec_dir.glob("lec_*.typ"), key=_lecture_sort_key)


def sync_master(course_dir: Path) -> list[Path]:
    master_path = course_dir / "master.typ"
    if not master_path.exists():
        raise FileNotFoundError(f"未找到 master.typ: {master_path}")

    lectures = list_lecture_files(course_dir)
    lines = ["#let lecture-files = ("]
    for lec in lectures:
        rel = f"lectures/{lec.name}"
        lines.append(f'  "{rel}",')
    lines.append(")")
    block = "\n".join([BEGIN_MARKER, *lines, END_MARKER])

    content = master_path.read_text(encoding="utf-8")
    pattern = re.compile(
        re.escape(BEGIN_MARKER) + r".*?" + re.escape(END_MARKER),
        flags=re.DOTALL,
    )
    if pattern.search(content):
        updated = pattern.sub(block, content)
    else:
        updated = content.rstrip() + "\n\n" + block + "\n"

    master_path.write_text(updated, encoding="utf-8")
    return lectures


def cmd_init_course(args: argparse.Namespace) -> int:
    base_dir = Path(args.base_dir)
    if not base_dir.is_absolute():
        base_dir = REPO_ROOT / base_dir
    course_dir = base_dir / args.slug

    if course_dir.exists() and not args.force:
        print(f"[错误] 课程目录已存在: {course_dir}（如需覆盖请加 --force）", file=sys.stderr)
        return 1

    if course_dir.exists() and args.force:
        shutil.rmtree(course_dir)

    shutil.copytree(COURSE_TEMPLATE_DIR, course_dir)
    (course_dir / "figures").mkdir(parents=True, exist_ok=True)

    title = args.title or args.slug
    short_title = args.short_title or title
    semester = args.semester or f"{dt.date.today().year} 学期"

    info_yaml = (
        f'title: "{_yaml_escape(title)}"\n'
        f'short_title: "{_yaml_escape(short_title)}"\n'
        f'author: "{_yaml_escape(args.author)}"\n'
        f'instructor: "{_yaml_escape(args.instructor)}"\n'
        f'semester: "{_yaml_escape(semester)}"\n'
        f"recent_lectures: {args.recent}\n"
    )
    (course_dir / "info.yaml").write_text(info_yaml, encoding="utf-8")

    # 更新第 1 讲日期为今天
    lec1 = course_dir / "lectures" / "lec_01.typ"
    if lec1.exists():
        today = dt.date.today().isoformat()
        lec1_text = lec1.read_text(encoding="utf-8")
        lec1_text = re.sub(r'"\d{4}-\d{2}-\d{2}"', f'"{today}"', lec1_text, count=1)
        lec1.write_text(lec1_text, encoding="utf-8")

    sync_master(course_dir)
    print(f"[完成] 已初始化课程: {course_dir}")
    return 0


def cmd_new_lec(args: argparse.Namespace) -> int:
    course_dir = Path(args.course_dir)
    if not course_dir.is_absolute():
        course_dir = (Path.cwd() / course_dir).resolve()
    if not course_dir.exists():
        print(f"[错误] 课程目录不存在: {course_dir}", file=sys.stderr)
        return 1

    lec_dir = course_dir / "lectures"
    lec_dir.mkdir(parents=True, exist_ok=True)
    existing = list_lecture_files(course_dir)
    next_num = 1
    if existing:
        last_num, _ = _lecture_sort_key(existing[-1])
        next_num = last_num + 1

    lec_file = lec_dir / f"lec_{next_num:02d}.typ"
    date_str = args.date or dt.date.today().isoformat()
    topic = args.topic

    content = (
        '#import "/templates/lib.typ": *\n\n'
        f'#lecture-header({next_num}, "{date_str}", "{_yaml_escape(topic)}")\n\n'
        f"= {topic}\n\n"
        f"在此记录第 {next_num} 讲笔记。\n"
    )
    lec_file.write_text(content, encoding="utf-8")
    lectures = sync_master(course_dir)
    print(f"[完成] 已新建 {lec_file.name}（共 {len(lectures)} 讲），并已同步 master.typ")
    return 0


def cmd_sync_master(args: argparse.Namespace) -> int:
    course_dir = Path(args.course_dir).resolve()
    lectures = sync_master(course_dir)
    print(f"[完成] 已同步 {course_dir / 'master.typ'}（共 {len(lectures)} 讲）")
    return 0


def _run_typst(subcommand: str, args: argparse.Namespace) -> int:
    course_dir = Path(args.course_dir).resolve()
    master_path = course_dir / "master.typ"
    if not master_path.exists():
        print(f"[错误] 未找到 master.typ: {master_path}", file=sys.stderr)
        return 1

    output_path = Path(args.output).resolve() if args.output else (course_dir / "master.pdf")
    output_path.parent.mkdir(parents=True, exist_ok=True)

    cmd = ["typst", subcommand, "--root", str(REPO_ROOT)]
    if args.recent is not None:
        cmd.extend(["--input", "mode=recent", "--input", f"recent={args.recent}"])
    else:
        cmd.extend(["--input", "mode=all"])
    if getattr(args, "final", False):
        cmd.extend(["--input", "draft=false"])
    cmd.extend([str(master_path), str(output_path)])

    print("[执行]", " ".join(cmd))
    res = subprocess.run(cmd)
    return res.returncode


def cmd_build(args: argparse.Namespace) -> int:
    return _run_typst("compile", args)


def cmd_watch(args: argparse.Namespace) -> int:
    return _run_typst("watch", args)


def _extract_balanced(text: str, start_idx: int, open_ch: str, close_ch: str) -> tuple[str, int]:
    """从 start_idx（指向 open_ch）提取配对括号内的原文及闭合后索引。"""
    if start_idx >= len(text) or text[start_idx] != open_ch:
        return "", start_idx
    depth = 0
    in_str = False
    i = start_idx
    while i < len(text):
        ch = text[i]
        if ch == "\\":
            i += 2
            continue
        if in_str:
            if ch == '"':
                in_str = False
            i += 1
            continue
        if ch == '"':
            in_str = True
            i += 1
            continue
        if ch == open_ch:
            depth += 1
        elif ch == close_ch:
            depth -= 1
            if depth == 0:
                return text[start_idx + 1 : i], i + 1
        i += 1
    return text[start_idx + 1 :], len(text)


def scan_course_review(course_dir: Path) -> dict[str, object]:
    """扫描课程讲义中所有未解决的 #doubt、#proof-todo 与未配对解答的 #exercise。"""
    files = list_lecture_files(course_dir)
    if not files and course_dir.is_file():
        files = [course_dir]
        course_dir = course_dir.parent

    doubts: list[dict[str, object]] = []
    proof_todos: list[dict[str, object]] = []
    exercises: list[dict[str, object]] = []
    solved_labels: set[str] = set()

    call_re = re.compile(r"#(doubt|proof-todo|exercise|solution)\b")

    for fp in files:
        text = fp.read_text(encoding="utf-8", errors="replace")
        rel = fp.relative_to(course_dir).as_posix() if fp.is_relative_to(course_dir) else fp.name

        for m in call_re.finditer(text):
            kind = m.group(1)
            line_no = text.count("\n", 0, m.start()) + 1
            # 跳过行注释内的示例
            line_start = text.rfind("\n", 0, m.start()) + 1
            if text[line_start : m.start()].lstrip().startswith("//"):
                continue

            pos = m.end()
            args_str = ""
            if pos < len(text) and text[pos] == "(":
                args_str, pos = _extract_balanced(text, pos, "(", ")")
            while pos < len(text) and text[pos] in " \t":
                pos += 1
            body_str = ""
            if pos < len(text) and text[pos] == "[":
                body_str, pos = _extract_balanced(text, pos, "[", "]")

            snippet = re.sub(r"\s+", " ", body_str).strip()
            if len(snippet) > 90:
                snippet = snippet[:87] + "..."

            if kind == "solution":
                ex_m = re.search(r'\bex\s*:\s*(?:<([^>]+)>|"([^"]+)")', args_str)
                if ex_m:
                    solved_labels.add((ex_m.group(1) or ex_m.group(2)).strip())
                continue

            if kind in ("doubt", "proof-todo"):
                if re.search(r"\bresolved\s*:\s*true\b", args_str):
                    continue
                topic_m = re.search(r'\btopic\s*:\s*"([^"]+)"', args_str)
                entry = {
                    "kind": kind,
                    "file": rel,
                    "path": str(fp),
                    "line": line_no,
                    "topic": topic_m.group(1) if topic_m else "",
                    "summary": snippet,
                }
                if kind == "doubt":
                    doubts.append(entry)
                else:
                    proof_todos.append(entry)
            elif kind == "exercise":
                tail = text[pos : pos + 64]
                lbl_m = re.match(r"\s*<([^>]+)>", tail)
                if not lbl_m:
                    continue
                title_m = re.search(r'\btitle\s*:\s*"([^"]+)"', args_str)
                exercises.append({
                    "kind": "exercise",
                    "label": lbl_m.group(1).strip(),
                    "title": title_m.group(1) if title_m else "",
                    "file": rel,
                    "path": str(fp),
                    "line": line_no,
                    "summary": snippet,
                })

    unsolved = [ex for ex in exercises if ex["label"] not in solved_labels]
    return {
        "course_dir": str(course_dir),
        "doubts": doubts,
        "proof_todos": proof_todos,
        "unsolved_exercises": unsolved,
        "solved_count": len(exercises) - len(unsolved),
        "total_exercises": len(exercises),
    }


def cmd_review(args: argparse.Namespace) -> int:
    course_dir = Path(args.course_dir)
    if not course_dir.is_absolute():
        course_dir = (Path.cwd() / course_dir).resolve()
    if not course_dir.exists():
        print(f"[错误] 路径不存在: {course_dir}", file=sys.stderr)
        return 1

    report = scan_course_review(course_dir)
    if args.json:
        print(json.dumps(report, ensure_ascii=False, indent=2))
    else:
        doubts = report["doubts"]
        todos = report["proof_todos"]
        unsolved = report["unsolved_exercises"]
        print(f"=== 课后整理清单: {course_dir.name} ===")
        print(
            f"统计：存疑 {len(doubts)} 条 | 证明待补 {len(todos)} 条 | "
            f"未解标记习题 {len(unsolved)}/{report['total_exercises']} 道"
        )
        if doubts:
            print("\n[存疑 / 没听懂]")
            for it in doubts:
                topic = f"（{it['topic']}）" if it["topic"] else ""
                print(f"  - {it['file']}:{it['line']} {topic}{it['summary']}")
        if todos:
            print("\n[证明与推导待补]")
            for it in todos:
                topic = f"（{it['topic']}）" if it["topic"] else ""
                print(f"  - {it['file']}:{it['line']} {topic}{it['summary']}")
        if unsolved:
            print("\n[未配对解答的习题]")
            for it in unsolved:
                title = f"（{it['title']}）" if it["title"] else ""
                print(f"  - {it['file']}:{it['line']} <{it['label']}>{title} {it['summary']}")
        if not doubts and not todos and not unsolved:
            print("\n全部课堂存疑、待补证明与标记习题均已清空！")

    if args.export:
        out = Path(args.export)
        if not out.is_absolute():
            out = (Path.cwd() / out).resolve()
        md_lines = [f"# {course_dir.name} 课后待补清单", ""]
        md_lines.append("## 课堂存疑")
        if report["doubts"]:
            for it in report["doubts"]:
                topic = f"**{it['topic']}**：" if it["topic"] else ""
                md_lines.append(f"- [ ] `{it['file']}:{it['line']}` {topic}{it['summary']}")
        else:
            md_lines.append("- （无）")
        md_lines.extend(["", "## 证明待补"])
        if report["proof_todos"]:
            for it in report["proof_todos"]:
                topic = f"**{it['topic']}**：" if it["topic"] else ""
                md_lines.append(f"- [ ] `{it['file']}:{it['line']}` {topic}{it['summary']}")
        else:
            md_lines.append("- （无）")
        md_lines.extend(["", "## 未配对解答的习题"])
        if report["unsolved_exercises"]:
            for it in report["unsolved_exercises"]:
                title = f"（{it['title']}）" if it["title"] else ""
                md_lines.append(f"- [ ] `{it['file']}:{it['line']}` `<{it['label']}>`{title} {it['summary']}")
        else:
            md_lines.append("- （无）")
        out.parent.mkdir(parents=True, exist_ok=True)
        out.write_text("\n".join(md_lines) + "\n", encoding="utf-8")
        print(f"\n[完成] 已导出 Markdown 复盘清单: {out}")

    return 0


def cmd_list(args: argparse.Namespace) -> int:
    base_dir = Path(args.base_dir)
    if not base_dir.is_absolute():
        base_dir = REPO_ROOT / base_dir
    if not base_dir.exists():
        print(f"目录不存在（尚未创建课程）: {base_dir}")
        return 0

    found = False
    for child in sorted(base_dir.iterdir()):
        if child.is_dir() and (child / "master.typ").exists():
            found = True
            lecs = list_lecture_files(child)
            print(f"- {child.name:<24} ({len(lecs)} 讲)  {child}")
    if not found:
        print(f"在 {base_dir} 下未发现包含 master.typ 的课程目录。")
    return 0


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        prog="castel_notes.py",
        description="castel-typst 课程与讲义管理工具（跨平台）",
    )
    sub = parser.add_subparsers(dest="command", required=True)

    p_init = sub.add_parser("init-course", help="基于模板创建一门新课程")
    p_init.add_argument("slug", help="课程目录短名（建议英文，如 real-analysis）")
    p_init.add_argument("--title", default="", help="课程中文全称")
    p_init.add_argument("--short-title", default="", help="页眉课程简称")
    p_init.add_argument("--author", default="笔记作者", help="作者")
    p_init.add_argument("--instructor", default="", help="授课教师")
    p_init.add_argument("--semester", default="", help="学期")
    p_init.add_argument("--recent", type=int, default=2, help="默认快速预览的最近讲数")
    p_init.add_argument("--base-dir", default="courses", help="课程存放根目录（默认 courses/）")
    p_init.add_argument("--force", action="store_true", help="若目录已存在则覆盖")
    p_init.set_defaults(func=cmd_init_course)

    p_lec = sub.add_parser("new-lec", help="在指定课程中新建下一讲并自动更新 master.typ")
    p_lec.add_argument("course_dir", help="课程目录路径")
    p_lec.add_argument("--topic", required=True, help="本讲主题（中文）")
    p_lec.add_argument("--date", default="", help="日期（YYYY-MM-DD，默认今天）")
    p_lec.set_defaults(func=cmd_new_lec)

    p_sync = sub.add_parser("sync-master", help="按 lectures/ 目录重新同步 master.typ")
    p_sync.add_argument("course_dir", help="课程目录路径")
    p_sync.set_defaults(func=cmd_sync_master)

    p_build = sub.add_parser("build", help="编译课程 PDF（支持全量、最近 N 讲或终稿去草稿模式）")
    p_build.add_argument("course_dir", help="课程目录路径")
    p_build.add_argument("--recent", type=int, default=None, help="仅编译最近 N 讲")
    p_build.add_argument("--final", action="store_true", help="导出终稿：隐藏 #doubt / #proof-todo 与汇总页")
    p_build.add_argument("-o", "--output", default="", help="输出 PDF 路径")
    p_build.set_defaults(func=cmd_build)

    p_watch = sub.add_parser("watch", help="开启 Typst 实时监听编译")
    p_watch.add_argument("course_dir", help="课程目录路径")
    p_watch.add_argument("--recent", type=int, default=None, help="仅实时编译最近 N 讲")
    p_watch.add_argument("--final", action="store_true", help="终稿预览模式（隐藏草稿标记）")
    p_watch.add_argument("-o", "--output", default="", help="输出 PDF 路径")
    p_watch.set_defaults(func=cmd_watch)

    p_review = sub.add_parser("review", help="扫描并汇总全课程未处理的 #doubt、#proof-todo 与未解习题")
    p_review.add_argument("course_dir", help="课程目录或单个 .typ 文件路径")
    p_review.add_argument("--json", action="store_true", help="以 JSON 格式输出（供编辑器集成）")
    p_review.add_argument("--export", default="", help="可选：导出 Markdown 课后待补清单路径")
    p_review.set_defaults(func=cmd_review)

    p_list = sub.add_parser("list", help="列出指定目录下的全部课程")
    p_list.add_argument("--base-dir", default="courses", help="课程根目录（默认 courses/）")
    p_list.set_defaults(func=cmd_list)

    return parser


def main(argv: list[str] | None = None) -> int:
    parser = build_parser()
    args = parser.parse_args(argv)
    return args.func(args)


if __name__ == "__main__":
    raise SystemExit(main())
