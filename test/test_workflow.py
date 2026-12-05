#!/usr/bin/env python3
"""
test_workflow.py — castel-typst 端到端自动化验证脚本
检查项目：
  1. 双讲中文示例课程全量编译（mode=all）与零警告校验
  2. 双讲示例课程增量模式编译（mode=recent, recent=1）
  3. Snippet 练习场编译
  4. CLI 全流程测试（init-course -> new-lec -> fig_helper create -> build）
  5. VS Code JSON、HyperSnips 语法结构与 Neovim Lua 语法校验
"""

from __future__ import annotations

import importlib.util
import io
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor
from contextlib import redirect_stdout
from pathlib import Path
from unittest.mock import patch

REPO_ROOT = Path(__file__).resolve().parent.parent
TEST_DIR = REPO_ROOT / "test"
OUT_DIR = TEST_DIR / "output"
SCRIPTS_DIR = REPO_ROOT / "scripts"


def run_cmd(
    cmd: list[str], cwd: Path = REPO_ROOT, env: dict[str, str] | None = None
) -> subprocess.CompletedProcess[str]:
    return subprocess.run(
        cmd,
        cwd=str(cwd),
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
        env=env,
    )


def assert_typst_compile(typ_file: Path, pdf_file: Path, extra_args: list[str] | None = None) -> None:
    pdf_file.parent.mkdir(parents=True, exist_ok=True)
    cmd = ["typst", "compile", "--root", str(REPO_ROOT)]
    if extra_args:
        cmd.extend(extra_args)
    cmd.extend([str(typ_file), str(pdf_file)])

    res = run_cmd(cmd)
    if res.returncode != 0:
        raise AssertionError(f"Typst 编译失败 ({typ_file}):\nSTDOUT:\n{res.stdout}\nSTDERR:\n{res.stderr}")
    if "warning:" in res.stderr.lower():
        raise AssertionError(f"Typst 编译产生警告 ({typ_file}):\n{res.stderr}")
    if not pdf_file.exists() or pdf_file.stat().st_size < 1000:
        raise AssertionError(f"生成的 PDF 无效或过小: {pdf_file}")


def test_demo_course_compile() -> str:
    master = TEST_DIR / "demo-course" / "master.typ"
    out_all = OUT_DIR / "demo-course-all.pdf"
    out_recent = OUT_DIR / "demo-course-recent.pdf"

    assert_typst_compile(master, out_all, ["--input", "mode=all"])
    assert_typst_compile(master, out_recent, ["--input", "mode=recent", "--input", "recent=1"])

    size_all = out_all.stat().st_size
    size_recent = out_recent.stat().st_size
    return f"all={size_all}B, recent(1)={size_recent}B"


def test_snippet_playground_compile() -> str:
    src = TEST_DIR / "snippet-playground.typ"
    out = OUT_DIR / "snippet-playground.pdf"
    assert_typst_compile(src, out)
    return f"pdf={out.stat().st_size}B"


def test_cli_end_to_end() -> str:
    tmp_base = TEST_DIR / "tmp_cli_test"
    if tmp_base.exists():
        shutil.rmtree(tmp_base)

    try:
        notes_cli = SCRIPTS_DIR / "castel_notes.py"
        fig_cli = SCRIPTS_DIR / "fig_helper.py"

        # 1. 初始化测试课程
        r1 = run_cmd([
            sys.executable, str(notes_cli), "init-course", "linear-algebra",
            "--title", "高等代数测试课",
            "--short-title", "高等代数",
            "--author", "自动测试",
            "--base-dir", str(tmp_base),
        ])
        if r1.returncode != 0:
            raise AssertionError(f"init-course 失败:\n{r1.stderr}")

        course_dir = tmp_base / "linear-algebra"
        assert (course_dir / "master.typ").exists(), "缺少 master.typ"
        assert (course_dir / "lectures" / "lec_01.typ").exists(), "缺少 lec_01.typ"

        # 2. 新增第 2 讲并自动同步 master.typ
        r2 = run_cmd([
            sys.executable, str(notes_cli), "new-lec", str(course_dir),
            "--topic", "特征值与特征向量",
            "--date", "2026-09-14",
        ])
        if r2.returncode != 0:
            raise AssertionError(f"new-lec 失败:\n{r2.stderr}")
        assert (course_dir / "lectures" / "lec_02.typ").exists(), "缺少 lec_02.typ"
        master_text = (course_dir / "master.typ").read_text(encoding="utf-8")
        assert "lectures/lec_02.typ" in master_text, "master.typ 未自动包含 lec_02.typ"

        # 3. 创建 SVG 插图并插入第 2 讲
        r3 = run_cmd([
            sys.executable, str(fig_cli), "create", "eigen-plane",
            "--dir", str(course_dir / "figures"),
            "--caption", "特征空间示意图",
        ])
        if r3.returncode != 0:
            raise AssertionError(f"fig_helper create 失败:\n{r3.stderr}")
        assert (course_dir / "figures" / "eigen-plane.svg").exists(), "未生成 SVG 文件"

        lec2 = course_dir / "lectures" / "lec_02.typ"
        lec2.write_text(
            lec2.read_text(encoding="utf-8")
            + '\n#incfig(image("../figures/eigen-plane.svg", width: 76%), caption: [特征空间示意图]) <fig:eigen>\n',
            encoding="utf-8",
        )

        # 4. 调用 CLI 编译该临时课程
        out_pdf = OUT_DIR / "cli-generated-course.pdf"
        r4 = run_cmd([
            sys.executable, str(notes_cli), "build", str(course_dir),
            "-o", str(out_pdf),
        ])
        if r4.returncode != 0:
            raise AssertionError(f"CLI build 失败:\n{r4.stdout}\n{r4.stderr}")
        assert out_pdf.exists() and out_pdf.stat().st_size > 1000, "CLI 编译 PDF 异常"

        return f"init+new-lec+fig+build OK ({out_pdf.stat().st_size}B)"
    finally:
        if tmp_base.exists():
            shutil.rmtree(tmp_base)


def test_editor_configs() -> str:
    # 1. 校验所有 JSON 配置文件
    json_files = [
        REPO_ROOT / ".vscode" / "settings.json",
        REPO_ROOT / ".vscode" / "tasks.json",
        REPO_ROOT / "editor" / "vscode" / "extensions.json",
        REPO_ROOT / "editor" / "vscode" / "settings.json",
        REPO_ROOT / "editor" / "vscode" / "keybindings.json",
        REPO_ROOT / "editor" / "vscode" / "tasks.json",
        REPO_ROOT / "editor" / "vscode" / "smart-ime-extension" / "package.json",
    ]
    for jf in json_files:
        data = json.loads(jf.read_text(encoding="utf-8"))
        assert data is not None, f"空 JSON: {jf}"

    # 2. 校验 HyperSnips 块结构完整性（若本机安装了 orangex4.hsnips 与 node，同时调用真实解析器校验）
    hsnips_path = REPO_ROOT / "editor" / "vscode" / "snippets" / "typst.hsnips"
    hsnips_text = hsnips_path.read_text(encoding="utf-8")
    assert "global" in hsnips_text and "endglobal" in hsnips_text, "hsnips 缺少 global 块"
    starts = len(re.findall(r"(?m)^snippet\s+", hsnips_text))
    ends = len(re.findall(r"(?m)^endsnippet\s*$", hsnips_text))
    if starts == 0 or starts != ends:
        raise AssertionError(f"typst.hsnips 中 snippet({starts}) 与 endsnippet({ends}) 数量不匹配")

    hsnips_note = f"{starts} rules"
    node_exe = shutil.which("node")
    ext_root = Path.home() / ".vscode" / "extensions"
    if node_exe and ext_root.exists():
        parsers = sorted(ext_root.glob("orangex4.hsnips-*/out/parser.js"))
        if parsers:
            js = (
                f"const fs=require('fs');"
                f"const p=require({json.dumps(str(parsers[-1]))});"
                f"delete global.require;"
                f"const s=p.parse(fs.readFileSync({json.dumps(str(hsnips_path))},'utf8'));"
                f"if(s.length!=={starts}) throw new Error('count mismatch '+s.length);"
            )
            r_node = run_cmd([node_exe, "-e", js])
            if r_node.returncode != 0:
                raise AssertionError(f"orangex4.hsnips 真实解析失败:\n{r_node.stderr}")
            hsnips_note = f"{starts} rules (orangex4-parser OK)"

    # 3. 校验 VS Code smart-ime 数学区解析逻辑与 Windows 原生输入法脚本
    ime_note = "skip"
    if node_exe:
        ext_js = REPO_ROOT / "editor" / "vscode" / "smart-ime-extension" / "extension.js"
        smart_js = (
            "const M=require('module');const orig=M._load;"
            "M._load=function(r){if(r==='vscode')return{Position:class{constructor(l,c){this.line=l;this.character=c}},"
            "Range:class{constructor(a,b){this.start=a;this.end=b}},StatusBarAlignment:{Right:2},window:{},workspace:{},commands:{}};return orig.apply(this,arguments);};"
            f"const {{getTypstCursorContext,isInsideMath,computeSmartTabAction}}=require({json.dumps(str(ext_js))});"
            "const mkDoc=lines=>({lineCount:lines.length,lineAt:i=>({text:lines[i]}),getText:r=>{let out=[];for(let i=r.start.line;i<=r.end.line;i++){let s=lines[i];if(i===r.end.line)s=s.slice(0,r.end.character);if(i===r.start.line)s=s.slice(r.start.character);out.push(s);}return out.join('\\n');}});"
            "const cs=[['中文正文',false],['中文 $x+1',true],['中文 $x+1$ 中文',false],['中文 \\\\$不是公式',false],"
            "['`code $x` 正文',false],['// 注释 $x\\n正文',false],['$ x \"且',false],['$ x \"且\" y',true]];"
            "for(const [t,e] of cs){const ls=t.split('\\n');const g=isInsideMath(mkDoc(ls),{line:ls.length-1,character:ls[ls.length-1].length});if(g!==e)throw new Error('math fail:'+t);}"
            "const zc=["
            "['#theorem(title: ','code'],"
            "['#theorem(title: \"中文','text'],"
            "['#theorem(title: \"中文\")[正文 ','text'],"
            "['#theorem(title: \"中文\")[正文 $x + 1','math'],"
            "['#incfig(image(\"figures/a.svg','code'],"
            "['#incfig(image(\"figures/a.svg\", width: 78%), caption: [图题','text'],"
            "['#incfig(image(\"a.svg\"), caption: [图]) <fig:a','code'],"
            "['$ E = m c^2 $ <','code'],"
            "['如 @','code'],"
            "['如 @thm:supremum','code'],"
            "['联系 user@email.com','text'],"
            "['$ #text(fill: red)[中文','text'],"
            "['#import \"/templates/lib.typ','code'],"
            "['#show: note-setup.with(title: \"笔记','text']"
            "];"
            "for(const [t,ez] of zc){const ls=t.split('\\n');const ctx=getTypstCursorContext(mkDoc(ls),{line:ls.length-1,character:ls[ls.length-1].length});if(ctx.zone!==ez)throw new Error('3mode fail:'+t+' got '+JSON.stringify(ctx));}"
            "const figLine='#incfig(image(\"figures/fig-20261205-170000.svg\", width: 78%), caption: [fig-20261205-170000]) <fig:fig-20261205-170000>';"
            "const d1=mkDoc([figLine]);"
            "const a1=computeSmartTabAction(d1,{active:{line:0,character:figLine.length},start:{line:0,character:figLine.length},end:{line:0,character:figLine.length},isEmpty:true});"
            "if(a1.action!=='select'||figLine.slice(a1.start.character,a1.end.character)!=='fig-20261205-170000')throw new Error('fig select fail:'+JSON.stringify(a1));"
            "const a2=computeSmartTabAction(d1,{active:{line:0,character:a1.end.character},start:{line:0,character:a1.start.character},end:{line:0,character:a1.end.character},isEmpty:false});"
            "if(a2.action!=='nextLine')throw new Error('fig nextLine fail:'+JSON.stringify(a2));"
            "const fig2='#incfig(image(\"figures/demo.png\", width: 78%), caption: [demo]) <fig:demo>';"
            "const a2b=computeSmartTabAction(mkDoc([fig2]),{active:{line:0,character:fig2.length},start:{line:0,character:fig2.length},end:{line:0,character:fig2.length},isEmpty:true});"
            "if(a2b.action!=='select'||fig2.slice(a2b.start.character,a2b.end.character)!=='demo')throw new Error('fig slug select fail:'+JSON.stringify(a2b));"
            "const d2=mkDoc(['设 $sqrt(x + 1)$']);"
            "const a3=computeSmartTabAction(d2,{active:{line:0,character:13},start:{line:0,character:13},end:{line:0,character:13},isEmpty:true});"
            "if(a3.action!=='move'||a3.pos.character!==14)throw new Error('bracket tabout fail:'+JSON.stringify(a3));"
            "const a4=computeSmartTabAction(d2,{active:{line:0,character:14},start:{line:0,character:14},end:{line:0,character:14},isEmpty:true});"
            "if(a4.action!=='move'||a4.pos.character!==15)throw new Error('math tabout fail:'+JSON.stringify(a4));"
            "const s3='设 $(a + b) + (c + d)$';"
            "const a5=computeSmartTabAction(mkDoc([s3]),{active:{line:0,character:10},start:{line:0,character:10},end:{line:0,character:10},isEmpty:true});"
            "if(a5.action!=='move'||a5.pos.character!==s3.length)throw new Error('balanced pair skip fail:'+JSON.stringify(a5));"
            "const s4='$ x \"且\" y $';"
            "const a6=computeSmartTabAction(mkDoc([s4]),{active:{line:0,character:6},start:{line:0,character:6},end:{line:0,character:6},isEmpty:true});"
            "if(a6.action!=='move'||a6.pos.character!==7)throw new Error('math string tabout fail:'+JSON.stringify(a6));"
            "const d5=mkDoc(['$','  integral_0^1 (x^2 + 1) dd x','$']);"
            "const a7=computeSmartTabAction(d5,{active:{line:1,character:23},start:{line:1,character:23},end:{line:1,character:23},isEmpty:true});"
            "if(a7.action!=='move'||a7.pos.line!==1||a7.pos.character!==24)throw new Error('multiline paren fail:'+JSON.stringify(a7));"
            "const a8=computeSmartTabAction(d5,{active:{line:1,character:24},start:{line:1,character:24},end:{line:1,character:24},isEmpty:true});"
            "if(a8.action!=='move'||a8.pos.line!==2||a8.pos.character!==1)throw new Error('multiline dollar fail:'+JSON.stringify(a8));"
        )
        r_smart = run_cmd([node_exe, "-e", smart_js])
        if r_smart.returncode != 0:
            raise AssertionError(f"typst-smart-ime 数学区测试失败:\n{r_smart.stderr}")

    if sys.platform == "win32":
        win_ime = REPO_ROOT / "ime" / "scripts" / "win_ime_switch.py"
        r_ime = run_cmd([sys.executable, str(win_ime), "get"])
        if r_ime.returncode != 0 or r_ime.stdout.strip() not in ("en", "zh"):
            raise AssertionError(f"win_ime_switch.py 异常: {r_ime.stdout} {r_ime.stderr}")
        ime_note = f"win-imm32({r_ime.stdout.strip()})+smart-ime(8 cases)"

    # 4. 校验所有 Neovim Lua 文件语法（优先使用 nvim --headless 调用 LuaJIT loadfile）
    lua_files = sorted((REPO_ROOT / "editor" / "nvim").rglob("*.lua"))
    assert len(lua_files) >= 5, "Lua 配置数量不足"
    nvim = shutil.which("nvim")
    lua_check_note = "static"
    if nvim:
        lua_expr = "; ".join(
            f'assert(loadfile([=[{str(lf)}]=]))' for lf in lua_files
        )
        res = run_cmd([nvim, "--headless", "-u", "NONE", "-c", f"lua {lua_expr}", "-c", "qa"])
        if res.returncode != 0:
            raise AssertionError(f"Neovim Lua 语法校验失败:\n{res.stderr}")
        lua_check_note = f"nvim-luajit({len(lua_files)} files)"

    return f"json={len(json_files)}, hsnips={hsnips_note}, ime={ime_note}, lua={lua_check_note}"


def test_clipboard_paste_preserves_files() -> str:
    spec = importlib.util.spec_from_file_location("fig_helper", SCRIPTS_DIR / "fig_helper.py")
    assert spec is not None and spec.loader is not None
    fig_helper = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(fig_helper)

    def capture(directory: Path, slug: str) -> Path:
        path = directory / f"{slug}{next(extensions)}"
        path.write_bytes(next(images))
        return path

    with tempfile.TemporaryDirectory() as directory:
        note = Path(directory) / "note.typ"
        figures = note.parent / "figures"
        figures.mkdir()
        existing = figures / "Graph.svg"
        existing.write_bytes(b"original SVG")
        args = fig_helper.build_parser().parse_args([
            "paste", "--source-file", str(note), "--name", "graph", "--caption", "同名图题", "--snippet-only",
        ])
        extensions = iter((".png", ".png", ".jpg"))
        images = iter((b"first screenshot", b"second screenshot", b"copied JPG"))
        with patch.object(fig_helper, "capture_clipboard_image", capture):
            for filename, content in (
                ("graph-2.png", b"first screenshot"),
                ("graph-3.png", b"second screenshot"),
                ("graph-4.jpg", b"copied JPG"),
            ):
                with redirect_stdout(io.StringIO()) as stdout:
                    assert fig_helper.cmd_paste(args) == 0
                path = figures / filename
                assert stdout.getvalue().strip() == (
                    f'#incfig(image("figures/{filename}", width: 78%), caption: [同名图题]) <fig:{path.stem}>'
                )
                assert path.read_bytes() == content
        assert existing.read_bytes() == b"original SVG"
        assert (figures / "graph-2.png").read_bytes() == b"first screenshot"

        extensions = iter((".png", ".jpg"))
        images = iter((b"concurrent screenshot A", b"concurrent screenshot B"))
        with patch.object(fig_helper, "capture_clipboard_image", capture):
            with ThreadPoolExecutor(max_workers=2) as pool:
                pasted = list(pool.map(lambda slug: fig_helper.save_clipboard_image(figures, slug), ["graph"] * 2))
        assert {path.stem for path in pasted} == {"graph-5", "graph-6"}
        assert {path.read_bytes() for path in pasted} == {b"concurrent screenshot A", b"concurrent screenshot B"}
        assert not list(figures.glob("*.paste-lock"))
    return "同名、不同扩展名与并发插入均保留原图和独立标签"


def test_vscode_uninstall_preserves_user_config() -> str:
    powershell = shutil.which("powershell") or shutil.which("pwsh")
    if not powershell:
        return "跳过（未安装 PowerShell）"

    with tempfile.TemporaryDirectory() as directory:
        root = Path(directory)
        appdata = root / "appdata"
        profile = appdata / "Code" / "User"
        snippets = profile / "hsnips" / "typst.hsnips"
        snippets.parent.mkdir(parents=True)
        settings = profile / "settings.json"
        settings.write_text(
            '{\n  "tinymist.exportPdf": "never", // 已有配置\n'
            '  "test.example": "https://example.org/,}", /* 保留注释 } */\n}\n// 文件结尾 }\n',
            encoding="utf-8",
        )
        bindings = profile / "keybindings.json"
        bindings.write_text('[\n  {"key":"f8","command":"user.before"} // 已有快捷键\n]\n', encoding="utf-8")
        original_snippets = b"original snippets\r\n"
        snippets.write_bytes(original_snippets)
        env = dict(os.environ, USERPROFILE=str(root), APPDATA=str(appdata))
        command = [
            powershell, "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass", "-File",
            str(SCRIPTS_DIR / "install_vscode.ps1"), "-SkipMarketplace",
        ]

        def install(*options: str) -> None:
            result = run_cmd(command + list(options), env=env)
            assert result.returncode == 0, result.stdout + result.stderr

        install()
        installed_settings = settings.read_text(encoding="utf-8")
        installed_bindings = bindings.read_text(encoding="utf-8")
        install()
        assert settings.read_text(encoding="utf-8") == installed_settings
        assert bindings.read_text(encoding="utf-8") == installed_bindings

        settings.write_text(installed_settings.replace("{", '{\n  "user.after": true,', 1).replace(
            '"tinymist.formatterMode": "typstyle"', '"tinymist.formatterMode": "user-choice"',
        ).replace('"[typst]": {', '"[typst]": {/* 我的注释 */'), encoding="utf-8")
        preview = '{"key":"alt+p","command":"typst-preview.preview","when":"editorTextFocus && editorLangId == typst"}'
        assert preview in installed_bindings
        bindings.write_text(installed_bindings.replace("[", '[\n  {"key":"f9","command":"user.after"},', 1).replace(
            preview, preview.replace("editorTextFocus", "editorTextFocus && userContext"),
        ), encoding="utf-8")
        install("-Uninstall")
        after_settings = settings.read_text(encoding="utf-8")
        after_bindings = bindings.read_text(encoding="utf-8")
        assert all(text in after_settings for text in (
            '"tinymist.exportPdf": "never"', '"user.after": true', '"tinymist.formatterMode": "user-choice"',
            "/* 我的注释 */", "// 文件结尾 }", '"https://example.org/,}"',
        ))
        assert '"castelSmartIme.repoRoot"' not in after_settings
        assert all(text in after_bindings for text in ("user.before", "user.after", "userContext", "// 已有快捷键"))
        assert "castelSmartIme.smartMath" not in after_bindings
        assert snippets.read_bytes() == original_snippets

        install()
        snippets.write_bytes(b"user edited snippets")
        install("-Uninstall")
        install("-Uninstall")
        assert settings.read_text(encoding="utf-8").split() == after_settings.split()
        assert bindings.read_text(encoding="utf-8").split() == after_bindings.split()
        assert snippets.read_bytes() == b"user edited snippets"
        assert not list((root / ".vscode" / "extensions").glob("castel-typst.typst-smart-ime-*"))
    return "重复安装、定向卸载、旧备份与用户后续修改"


def main() -> int:
    tests = [
        ("1. 双讲中文示例课程编译 (all & recent)", test_demo_course_compile),
        ("2. Snippet 练习场编译", test_snippet_playground_compile),
        ("3. CLI 建课/加讲/插图/编译全流程", test_cli_end_to_end),
        ("4. 编辑器配置文件语法校验 (JSON/hsnips/Lua)", test_editor_configs),
        ("5. 同名截图不覆盖", test_clipboard_paste_preserves_files),
        ("6. VS Code 安装和卸载保留用户配置", test_vscode_uninstall_preserves_user_config),
    ]

    print("=== castel-typst 自动化测试套件 ===")
    failed = 0
    for name, fn in tests:
        try:
            detail = fn()
            print(f"[PASS] {name} -> {detail}")
        except Exception as exc:
            failed += 1
            print(f"[FAIL] {name}\n       {exc}", file=sys.stderr)

    print("=" * 40)
    if failed:
        print(f"结果: {len(tests) - failed}/{len(tests)} 通过, {failed} 失败", file=sys.stderr)
        return 1
    print(f"结果: 全部 {len(tests)}/{len(tests)} 项测试通过！输出 PDF 位于 {OUT_DIR}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
