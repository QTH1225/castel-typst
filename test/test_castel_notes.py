#!/usr/bin/env python3
"""
test_castel_notes.py — castel_notes.py 纯 Python 课程管理逻辑单元测试（无需 typst 二进制）
"""

from __future__ import annotations

import importlib.util
import io
import tempfile
from contextlib import redirect_stdout
from pathlib import Path
from types import ModuleType

REPO_ROOT = Path(__file__).resolve().parent.parent
SCRIPTS_DIR = REPO_ROOT / "scripts"


def _load_module(name: str, path: Path) -> ModuleType:
    spec = importlib.util.spec_from_file_location(name, path)
    assert spec is not None and spec.loader is not None
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def test_new_lec_ignores_unnumbered_lecture_files() -> None:
    notes = _load_module("castel_notes", SCRIPTS_DIR / "castel_notes.py")
    with tempfile.TemporaryDirectory() as tmp:
        base = Path(tmp)
        with redirect_stdout(io.StringIO()):
            assert notes.main([
                "init-course", "real-analysis",
                "--title", "实分析",
                "--base-dir", str(base),
            ]) == 0
            course_dir = base / "real-analysis"
            lec_dir = course_dir / "lectures"

            assert notes.main([
                "new-lec", str(course_dir), "--topic", "数列极限", "--date", "2026-09-08",
            ]) == 0
            assert (lec_dir / "lec_02.typ").is_file()

            # 手动补充不带数字序号的专题讲义（list_lecture_files 的 lec_*.typ 也会收录它）
            (lec_dir / "lec_习题课.typ").write_text("= 习题课\n", encoding="utf-8")

            assert notes.main([
                "new-lec", str(course_dir), "--topic", "连续函数", "--date", "2026-09-09",
            ]) == 0

        expected = lec_dir / "lec_03.typ"
        assert expected.is_file(), (
            f"应新建 lec_03.typ，实际 lectures/ 文件为: {sorted(p.name for p in lec_dir.iterdir())}"
        )
        assert "#lecture-header(3," in expected.read_text(encoding="utf-8")
        assert not (lec_dir / "lec_1000000001.typ").exists()

        master_text = (course_dir / "master.typ").read_text(encoding="utf-8")
        assert '"lectures/lec_03.typ"' in master_text
        assert '"lectures/lec_习题课.typ"' in master_text
