#!/usr/bin/env python3
"""
fig_helper.py — 跨平台矢量画图与 PixPin/剪贴板截图插图管理脚本
复刻 Gilles Castel 的 `inkscape-figures` 工作流，深度适配 Typst 与 Inkscape 1.4+：

  1. create : 基于 `templates/figure-template.svg` 创建标准化 SVG 画布，复用常驻 Inkscape 打开并温和置顶；
              遵循 Castel 原版习惯：Ctrl+S 纯保存（Typst 预览实时刷新、不冲突），Ctrl+W 关闭当前画布并自动交还焦点给编辑器！
  2. edit   : 自动提取光标所在行的 SVG 或打开最近/指定 SVG 二次编辑。
  3. crop   : 调用 Inkscape CLI 自动裁去 SVG 四周多余空白边距（--export-area-drawing）。
  4. paste  : 一键保存 PixPin (Ctrl+~) / Win+Shift+S / 微信截图或复制的图片文件到 figures/ 并输出 `#incfig(...)`。
  5. daemon : 手动管理 Inkscape 后台预热常驻进程（start / stop / status）。
  6. list   : 列出当前课程 figures/ 目录中的全部图片资源。
"""

from __future__ import annotations

import argparse
import datetime as dt
import glob
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent
TEMPLATE_SVG_PATH = REPO_ROOT / "templates" / "figure-template.svg"
KEEPER_FILENAME = "castel-inkscape-keeper.svg"
KEEPER_SVG_PATH = Path(tempfile.gettempdir()) / KEEPER_FILENAME

FALLBACK_SVG_TEMPLATE = """<?xml version="1.0" encoding="UTF-8" standalone="no"?>
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 140 80" width="140mm" height="80mm">
  <defs>
    <marker id="arrow-end" viewBox="0 0 10 10" refX="8" refY="5" markerWidth="5" markerHeight="5" orient="auto-start-reverse">
      <path d="M 0 1.5 L 8.5 5 L 0 8.5 z" fill="#1e293b"/>
    </marker>
  </defs>
  <rect x="0" y="0" width="140" height="80" fill="#ffffff"/>
  <line x1="12" y1="68" x2="128" y2="68" stroke="#334155" stroke-width="0.45" marker-end="url(#arrow-end)"/>
  <line x1="18" y1="74" x2="18" y2="10" stroke="#334155" stroke-width="0.45" marker-end="url(#arrow-end)"/>
</svg>
"""

SUPPORTED_IMG_EXTS = {".png", ".svg", ".jpg", ".jpeg", ".webp", ".pdf"}


# ============================================================
# Windows 窗口管理与双向自动置顶/聚焦辅助（零第三方依赖）
# ============================================================
def _win32_apis():
    import ctypes
    from ctypes import wintypes

    user32 = ctypes.windll.user32
    kernel32 = ctypes.windll.kernel32

    user32.GetForegroundWindow.restype = wintypes.HWND
    user32.IsWindow.argtypes = [wintypes.HWND]
    user32.IsWindow.restype = wintypes.BOOL
    user32.IsWindowVisible.argtypes = [wintypes.HWND]
    user32.IsWindowVisible.restype = wintypes.BOOL
    user32.IsIconic.argtypes = [wintypes.HWND]
    user32.IsIconic.restype = wintypes.BOOL
    user32.ShowWindow.argtypes = [wintypes.HWND, ctypes.c_int]
    user32.ShowWindow.restype = wintypes.BOOL
    user32.BringWindowToTop.argtypes = [wintypes.HWND]
    user32.BringWindowToTop.restype = wintypes.BOOL
    user32.SetForegroundWindow.argtypes = [wintypes.HWND]
    user32.SetForegroundWindow.restype = wintypes.BOOL
    user32.SetWindowPos.argtypes = [
        wintypes.HWND,
        wintypes.HWND,
        ctypes.c_int,
        ctypes.c_int,
        ctypes.c_int,
        ctypes.c_int,
        wintypes.UINT,
    ]
    user32.SetWindowPos.restype = wintypes.BOOL
    user32.GetWindowTextW.argtypes = [wintypes.HWND, wintypes.LPWSTR, ctypes.c_int]
    user32.GetWindowTextW.restype = ctypes.c_int
    user32.GetWindowThreadProcessId.argtypes = [wintypes.HWND, ctypes.POINTER(wintypes.DWORD)]
    user32.GetWindowThreadProcessId.restype = wintypes.DWORD
    user32.AttachThreadInput.argtypes = [wintypes.DWORD, wintypes.DWORD, wintypes.BOOL]
    user32.AttachThreadInput.restype = wintypes.BOOL
    user32.PostMessageW.argtypes = [wintypes.HWND, wintypes.UINT, wintypes.WPARAM, wintypes.LPARAM]
    user32.PostMessageW.restype = wintypes.BOOL
    kernel32.GetCurrentThreadId.restype = wintypes.DWORD
    return ctypes, wintypes, user32, kernel32


def get_foreground_hwnd_windows() -> int:
    if sys.platform != "win32":
        return 0
    _, _, user32, _ = _win32_apis()
    return int(user32.GetForegroundWindow() or 0)


def force_foreground_windows(hwnd: int, allow_topmost_fallback: bool = False) -> bool:
    """温和切换窗口前台焦点：避免不必要的 ShowWindow 与 TOPMOST 脉冲，彻底消除 DWM/VS Code 闪屏。"""
    if sys.platform != "win32" or not hwnd:
        return False
    _, wintypes, user32, kernel32 = _win32_apis()
    if not user32.IsWindow(hwnd):
        return False

    fg = int(user32.GetForegroundWindow() or 0)
    if fg == hwnd:
        return True

    SW_RESTORE = 9
    if user32.IsIconic(hwnd):
        user32.ShowWindow(hwnd, SW_RESTORE)

    fg_tid = int(user32.GetWindowThreadProcessId(fg, None) or 0) if fg else 0
    tgt_tid = int(user32.GetWindowThreadProcessId(hwnd, None) or 0)
    cur_tid = int(kernel32.GetCurrentThreadId() or 0)

    attached_fg = False
    attached_tgt = False
    if fg_tid and fg_tid != cur_tid:
        attached_fg = bool(user32.AttachThreadInput(cur_tid, fg_tid, True))
    if tgt_tid and tgt_tid != cur_tid and tgt_tid != fg_tid:
        attached_tgt = bool(user32.AttachThreadInput(cur_tid, tgt_tid, True))

    try:
        user32.BringWindowToTop(hwnd)
        user32.SetForegroundWindow(hwnd)
        # 仅在常规切换确实被系统拦截且显式允许时，才降级使用一次无重绘 Z-Order 提升
        if allow_topmost_fallback and int(user32.GetForegroundWindow() or 0) != hwnd:
            SWP_NOSIZE = 0x0001
            SWP_NOMOVE = 0x0002
            SWP_NOACTIVATE = 0x0010
            HWND_TOPMOST = wintypes.HWND(-1)
            HWND_NOTOPMOST = wintypes.HWND(-2)
            user32.SetWindowPos(hwnd, HWND_TOPMOST, 0, 0, 0, 0, SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE)
            user32.SetWindowPos(hwnd, HWND_NOTOPMOST, 0, 0, 0, 0, SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE)
            user32.SetForegroundWindow(hwnd)
    finally:
        if attached_tgt:
            user32.AttachThreadInput(cur_tid, tgt_tid, False)
        if attached_fg:
            user32.AttachThreadInput(cur_tid, fg_tid, False)
    return True


def find_inkscape_windows_windows(
    svg_name: str = "",
    pid: int = 0,
    include_hidden: bool = False,
) -> list[int]:
    if sys.platform != "win32":
        return []
    ctypes, wintypes, user32, _ = _win32_apis()
    matched_by_name: list[int] = []
    matched_by_pid: list[int] = []
    name_low = svg_name.lower()

    CB = ctypes.WINFUNCTYPE(wintypes.BOOL, wintypes.HWND, wintypes.LPARAM)

    def _enum(hwnd, _lparam):
        if not include_hidden and not user32.IsWindowVisible(hwnd):
            return True
        buf = ctypes.create_unicode_buffer(512)
        user32.GetWindowTextW(hwnd, buf, 512)
        title = buf.value
        if not title:
            return True
        t_low = title.lower()
        if "inkscape" not in t_low:
            return True
        if name_low:
            if name_low in t_low:
                matched_by_name.append(int(hwnd))
            elif pid > 0:
                win_pid = wintypes.DWORD(0)
                user32.GetWindowThreadProcessId(hwnd, ctypes.byref(win_pid))
                if win_pid.value == pid and KEEPER_FILENAME.lower() not in t_low:
                    matched_by_pid.append(int(hwnd))
        else:
            matched_by_name.append(int(hwnd))
        return True

    user32.EnumWindows(CB(_enum), 0)
    return matched_by_name or matched_by_pid


def hide_window_windows(hwnd: int) -> None:
    if sys.platform != "win32" or not hwnd:
        return
    _, _, user32, _ = _win32_apis()
    user32.ShowWindow(hwnd, 0)  # SW_HIDE


def close_window_windows(hwnd: int) -> None:
    if sys.platform != "win32" or not hwnd:
        return
    _, _, user32, _ = _win32_apis()
    user32.PostMessageW(hwnd, 0x0010, 0, 0)  # WM_CLOSE


# ============================================================
# Inkscape 路径探测与后台常驻预热管理
# ============================================================
def sanitize_slug(name: str) -> str:
    slug = name.strip().lower()
    slug = re.sub(r"\s+", "-", slug)
    slug = re.sub(r"[^a-z0-9_-]", "", slug)
    return slug or f"fig-{dt.datetime.now().strftime('%Y%m%d-%H%M%S')}"


def find_inkscape_binary() -> str | None:
    env_bin = os.environ.get("CASTEL_INKSCAPE_PATH", "").strip()
    if env_bin and Path(env_bin).is_file():
        return env_bin

    which_bin = shutil.which("inkscape")
    if which_bin:
        return which_bin

    if sys.platform == "win32":
        common = [
            r"C:\Program Files\Inkscape\bin\inkscape.exe",
            r"C:\Program Files (x86)\Inkscape\bin\inkscape.exe",
        ]
        for c in common:
            if Path(c).is_file():
                return c
        try:
            import winreg

            for root_key in (winreg.HKEY_CURRENT_USER, winreg.HKEY_LOCAL_MACHINE):
                try:
                    with winreg.OpenKey(
                        root_key,
                        r"SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths\inkscape.exe",
                    ) as k:
                        val, _ = winreg.QueryValueEx(k, None)
                        if val and Path(val).is_file():
                            return val
                except OSError:
                    pass
        except Exception:
            pass
        for pattern in [
            r"C:\Program Files*\Inksc*\bin\inkscape.exe",
            r"D:\*\*\Inksc*\bin\inkscape.exe",
            r"D:\*\*\Inksp*\bin\inkscape.exe",
            r"E:\*\*\Inksc*\bin\inkscape.exe",
        ]:
            matches = glob.glob(pattern)
            if matches:
                return matches[0]
    elif sys.platform == "darwin":
        mac_bin = "/Applications/Inkscape.app/Contents/MacOS/inkscape"
        if Path(mac_bin).is_file():
            return mac_bin
    return None


def detect_editor(preferred: str) -> str | None:
    if preferred == "none":
        return None
    if preferred == "inkscape":
        return find_inkscape_binary()
    if preferred == "ipe":
        return shutil.which("ipe")
    return find_inkscape_binary() or shutil.which("ipe")


def ensure_keeper_svg_file() -> Path:
    if not KEEPER_SVG_PATH.exists():
        KEEPER_SVG_PATH.write_text(FALLBACK_SVG_TEMPLATE, encoding="utf-8")
    return KEEPER_SVG_PATH


def ensure_inkscape_keeper_running(inkscape_exe: str, wait_hide_sec: float = 5.0) -> bool:
    """
    确保后台存在一个 SW_HIDE 隐身的 Inkscape 预热画布（castel-inkscape-keeper.svg），
    让 Inkscape 1.4 单实例进程常驻内存，后续打开任意新画布只需 ~0.3 秒且不占任务栏。
    """
    if sys.platform != "win32":
        return False
    existing = find_inkscape_windows_windows(KEEPER_FILENAME, include_hidden=True)
    if existing:
        for h in existing:
            hide_window_windows(h)
        return True

    keeper_file = ensure_keeper_svg_file()
    si = subprocess.STARTUPINFO()
    si.dwFlags |= subprocess.STARTF_USESHOWWINDOW
    si.wShowWindow = 7  # SW_SHOWMINNOACTIVE：绝不抢走编辑器焦点
    subprocess.Popen(
        [inkscape_exe, str(keeper_file)],
        stdin=subprocess.DEVNULL,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
        startupinfo=si,
        creationflags=subprocess.DETACHED_PROCESS | subprocess.CREATE_NEW_PROCESS_GROUP,
    )

    deadline = time.monotonic() + wait_hide_sec
    while time.monotonic() < deadline:
        time.sleep(0.08)
        hwnds = find_inkscape_windows_windows(KEEPER_FILENAME, include_hidden=True)
        if hwnds:
            for h in hwnds:
                hide_window_windows(h)
            return True
    return False


def launch_detached(
    exe: str,
    target_file: Path,
    auto_close_on_save: bool = False,
    keep_warm: bool = True,
) -> None:
    initial_mtime = target_file.stat().st_mtime_ns if target_file.exists() else 0
    caller_hwnd = get_foreground_hwnd_windows()

    kwargs: dict = {}
    if sys.platform == "win32":
        kwargs["creationflags"] = subprocess.DETACHED_PROCESS | subprocess.CREATE_NEW_PROCESS_GROUP
    else:
        kwargs["start_new_session"] = True

    proc = subprocess.Popen(
        [exe, str(target_file)],
        stdin=subprocess.DEVNULL,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
        **kwargs,
    )

    if "inkscape" in Path(exe).name.lower():
        watcher_cmd = [
            sys.executable,
            str(Path(__file__).resolve()),
            "_watch-close",
            str(target_file),
            "--pid",
            str(proc.pid),
            "--mtime",
            str(initial_mtime),
            "--caller-hwnd",
            str(caller_hwnd),
            "--inkscape",
            exe,
        ]
        if not auto_close_on_save:
            watcher_cmd.append("--no-close")
        if not keep_warm:
            watcher_cmd.append("--no-warm")

        subprocess.Popen(
            watcher_cmd,
            stdin=subprocess.DEVNULL,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            **kwargs,
        )


def cmd_watch_close(args: argparse.Namespace) -> int:
    svg_path = Path(args.svg_path).resolve()
    initial_mtime = args.mtime
    pid = args.pid
    caller_hwnd = args.caller_hwnd
    inkscape_exe = args.inkscape or (find_inkscape_binary() or "")
    start_ts = time.monotonic()

    # 阶段 1：等待新画布窗口出现，仅在未获得前台焦点时温和切一次（完全不用 TOPMOST 脉冲，彻底杜绝闪烁）
    canvas_hwnd = 0
    if sys.platform == "win32":
        focus_deadline = time.monotonic() + 12.0
        while time.monotonic() < focus_deadline:
            hwnds = find_inkscape_windows_windows(svg_path.name, pid=pid, include_hidden=False)
            if hwnds:
                canvas_hwnd = hwnds[0]
                if get_foreground_hwnd_windows() != canvas_hwnd:
                    force_foreground_windows(canvas_hwnd, allow_topmost_fallback=False)
                break
            time.sleep(0.05)

    # 阶段 2：
    #   - 默认模式（Castel 标准流）：Ctrl+S 仅保存刷新预览不关窗；用户按 Ctrl+W 关闭当前画布后自动把焦点交还编辑器
    #   - 可选 --close-on-save 模式：检测到 Ctrl+S 写入完成后自动关闭当前画布
    while time.monotonic() - start_ts < args.timeout:
        time.sleep(0.2)

        if not args.no_close and svg_path.exists():
            try:
                st = svg_path.stat()
                if st.st_mtime_ns > initial_mtime and st.st_size > 20:
                    time.sleep(0.4)
                    text = svg_path.read_text(encoding="utf-8", errors="ignore")
                    if "</svg>" in text:
                        if sys.platform == "win32":
                            hwnds = find_inkscape_windows_windows(svg_path.name, pid=pid, include_hidden=False)
                            if not hwnds and canvas_hwnd:
                                hwnds = [canvas_hwnd]
                            if not args.no_warm and inkscape_exe:
                                if not find_inkscape_windows_windows(KEEPER_FILENAME, include_hidden=True):
                                    ensure_inkscape_keeper_running(inkscape_exe, wait_hide_sec=4.0)
                            for h in hwnds:
                                close_window_windows(h)
                            if caller_hwnd:
                                time.sleep(0.12)
                                if get_foreground_hwnd_windows() != caller_hwnd:
                                    force_foreground_windows(caller_hwnd, allow_topmost_fallback=False)
                        elif pid > 0:
                            try:
                                os.kill(pid, 15)
                            except OSError:
                                pass
                        return 0
            except OSError:
                pass

        # 监测到用户按 Ctrl+W 关闭当前画布后，平滑交还焦点给 VS Code / Neovim
        if sys.platform == "win32" and canvas_hwnd:
            hwnds = find_inkscape_windows_windows(svg_path.name, pid=pid, include_hidden=False)
            if not hwnds:
                if caller_hwnd and get_foreground_hwnd_windows() != caller_hwnd:
                    force_foreground_windows(caller_hwnd, allow_topmost_fallback=False)
                return 0
    return 0


# ============================================================
# 通用路径与剪贴板图片逻辑
# ============================================================
def resolve_figure_target(dir_arg: str | None, source_file: str | None) -> tuple[Path, Path | None]:
    src_path = Path(source_file).resolve() if source_file else None
    if dir_arg:
        fig_dir = Path(dir_arg).resolve()
    elif src_path is not None:
        parent = src_path.parent
        if parent.name.lower() == "lectures" or (parent.parent / "master.typ").exists():
            fig_dir = (parent.parent / "figures").resolve()
        else:
            fig_dir = (parent / "figures").resolve()
    else:
        fig_dir = (Path.cwd() / "figures").resolve()
    fig_dir.mkdir(parents=True, exist_ok=True)
    return fig_dir, src_path


def compute_rel_path(target_file: Path, source_file: Path | None) -> str:
    if source_file is not None:
        rel = os.path.relpath(target_file, source_file.parent)
        return rel.replace("\\", "/")
    return f"../figures/{target_file.name}"


def format_incfig(rel_path: str, caption: str, slug: str, width: str = "78%") -> str:
    return f'#incfig(image("{rel_path}", width: {width}), caption: [{caption}]) <fig:{slug}>'


def copy_text_to_clipboard(text: str) -> None:
    if sys.platform == "win32":
        subprocess.run(
            ["powershell", "-NoProfile", "-Command", "Set-Clipboard -Value ([Console]::In.ReadToEnd())"],
            input=text,
            text=True,
            encoding="utf-8",
            check=False,
        )
    elif sys.platform == "darwin" and shutil.which("pbcopy"):
        subprocess.run(["pbcopy"], input=text, text=True, check=False)
    elif shutil.which("wl-copy"):
        subprocess.run(["wl-copy"], input=text, text=True, check=False)
    elif shutil.which("xclip"):
        subprocess.run(["xclip", "-selection", "clipboard"], input=text, text=True, check=False)


def save_clipboard_image_windows(fig_dir: Path, slug: str) -> Path:
    png_target = fig_dir / f"{slug}.png"
    ps_script = r"""
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$PngTarget = $env:CASTEL_PNG_TARGET
$FigDir = $env:CASTEL_FIG_DIR
$Slug = $env:CASTEL_SLUG
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
if ([System.Windows.Forms.Clipboard]::ContainsImage()) {
    $img = [System.Windows.Forms.Clipboard]::GetImage()
    $img.Save($PngTarget, [System.Drawing.Imaging.ImageFormat]::Png)
    $img.Dispose()
    Write-Output "SAVED:$PngTarget"
    exit 0
}
if ([System.Windows.Forms.Clipboard]::ContainsFileDropList()) {
    $files = [System.Windows.Forms.Clipboard]::GetFileDropList()
    foreach ($f in $files) {
        $ext = [System.IO.Path]::GetExtension($f).ToLowerInvariant()
        if ($ext -in @('.png', '.svg', '.jpg', '.jpeg', '.webp', '.pdf')) {
            $dst = [System.IO.Path]::Combine($FigDir, "$Slug$ext")
            Copy-Item -LiteralPath $f -Destination $dst -Force
            Write-Output "SAVED:$dst"
            exit 0
        }
    }
}
Write-Error "NO_IMAGE_IN_CLIPBOARD"
exit 2
"""
    env = os.environ.copy()
    env["CASTEL_PNG_TARGET"] = str(png_target)
    env["CASTEL_FIG_DIR"] = str(fig_dir)
    env["CASTEL_SLUG"] = slug
    res = subprocess.run(
        ["powershell", "-NoProfile", "-STA", "-Command", ps_script],
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
        env=env,
    )
    if res.returncode != 0:
        raise RuntimeError("剪贴板中没有检测到图片或图片文件（请先用 PixPin Ctrl+~ / Win+Shift+S 截图或复制图片文件）。")
    for line in res.stdout.splitlines():
        if line.startswith("SAVED:"):
            return Path(line[len("SAVED:"):].strip())
    raise RuntimeError(f"保存剪贴板图片失败: {res.stdout} {res.stderr}")


def capture_clipboard_image(fig_dir: Path, slug: str) -> Path:
    if sys.platform == "win32":
        return save_clipboard_image_windows(fig_dir, slug)
    png_target = fig_dir / f"{slug}.png"
    if sys.platform == "darwin" and shutil.which("pngpaste"):
        res = subprocess.run(["pngpaste", str(png_target)], capture_output=True)
        if res.returncode == 0 and png_target.exists():
            return png_target
    elif shutil.which("wl-paste"):
        res = subprocess.run(["wl-paste", "--type", "image/png"], capture_output=True)
        if res.returncode == 0 and res.stdout:
            png_target.write_bytes(res.stdout)
            return png_target
    elif shutil.which("xclip"):
        res = subprocess.run(["xclip", "-selection", "clipboard", "-t", "image/png", "-o"], capture_output=True)
        if res.returncode == 0 and res.stdout:
            png_target.write_bytes(res.stdout)
            return png_target
    raise RuntimeError("当前系统未检测到可用的剪贴板图片读取工具或剪贴板无图片。")


def save_clipboard_image(fig_dir: Path, slug: str) -> Path:
    with tempfile.TemporaryDirectory(prefix="castel-paste-") as staging:
        captured = capture_clipboard_image(Path(staging), "clipboard")
        index = 1
        while True:
            stem = slug if index == 1 else f"{slug}-{index}"
            index += 1
            # Reserve the stem across extensions so the filename and label stay in sync.
            reservation = fig_dir / f".{stem}.paste-lock"
            try:
                reservation.mkdir()
            except FileExistsError:
                continue

            try:
                if any(path.stem.casefold() == stem.casefold() for path in fig_dir.iterdir()):
                    continue

                target = fig_dir / f"{stem}{captured.suffix}"
                with captured.open("rb") as source:
                    try:
                        output = target.open("xb")
                    except FileExistsError:
                        continue
                    try:
                        with output:
                            shutil.copyfileobj(source, output)
                    except BaseException:
                        target.unlink(missing_ok=True)
                        raise
                return target
            finally:
                reservation.rmdir()


# ============================================================
# 子命令实现
# ============================================================
def cmd_create(args: argparse.Namespace) -> int:
    fig_dir, src_path = resolve_figure_target(args.dir, args.source_file)
    raw_name = args.name or f"fig-{dt.datetime.now().strftime('%Y%m%d-%H%M%S')}"
    slug = sanitize_slug(raw_name)
    if not args.snippet_only and slug != raw_name.strip():
        print(f"[提示] 为避免跨平台路径与标签兼容问题，文件名已规范化为: {slug}.svg", file=sys.stderr)

    svg_path = fig_dir / f"{slug}.svg"
    if not svg_path.exists() or args.force:
        if TEMPLATE_SVG_PATH.is_file():
            shutil.copyfile(TEMPLATE_SVG_PATH, svg_path)
        else:
            svg_path.write_text(FALLBACK_SVG_TEMPLATE, encoding="utf-8")
        if not args.snippet_only:
            print(f"[完成] 已创建 Inkscape 矢量画布: {svg_path}")
    elif not args.snippet_only:
        print(f"[提示] 插图已存在，保留原文件: {svg_path}")

    if args.open:
        editor = detect_editor(args.tool)
        if editor:
            launch_detached(
                editor,
                svg_path,
                auto_close_on_save=args.close_on_save,
                keep_warm=not args.no_warm,
            )
            if not args.snippet_only:
                print(f"[启动] 已置顶唤起 {Path(editor).name}（Ctrl+S 保存刷新预览，Ctrl+W 关闭当前画布回到编辑器）")
        elif not args.snippet_only:
            print("[提示] 未检测到 Inkscape / Ipe，可设置环境变量 CASTEL_INKSCAPE_PATH 指定路径。", file=sys.stderr)

    rel_path = compute_rel_path(svg_path, src_path)
    caption = args.caption or raw_name
    snippet = format_incfig(rel_path, caption, slug, width=args.width)
    if args.copy_snippet:
        copy_text_to_clipboard(snippet)
    print(snippet)
    return 0


def cmd_edit(args: argparse.Namespace) -> int:
    fig_dir, src_path = resolve_figure_target(args.dir, args.source_file)
    target: Path | None = None

    if args.line:
        m = re.search(r'image\(\s*"([^"]+\.svg)"', args.line)
        if m and src_path is not None:
            candidate = (src_path.parent / m.group(1)).resolve()
            if candidate.is_file():
                target = candidate

    if target is None and args.name:
        raw = args.name.strip()
        cand = Path(raw)
        if not cand.is_absolute():
            if not raw.lower().endswith(".svg"):
                raw = f"{sanitize_slug(raw)}.svg"
            cand = (fig_dir / raw).resolve()
        if cand.is_file():
            target = cand
        else:
            print(f"[错误] 未找到矢量图: {cand}", file=sys.stderr)
            return 1

    if target is None:
        svgs = sorted(fig_dir.glob("*.svg"), key=lambda p: p.stat().st_mtime, reverse=True)
        if not svgs:
            print(f"[提示] 目录 {fig_dir} 中尚无 .svg 插图，请先新建一张。", file=sys.stderr)
            return 1
        if args.latest or len(svgs) == 1 or not sys.stdin.isatty():
            target = svgs[0]
        else:
            print("请选择要在 Inkscape 中编辑的矢量图（按最近修改排序）：")
            for idx, p in enumerate(svgs, 1):
                print(f"  [{idx}] {p.name}")
            choice = input("输入编号（直接回车打开 [1]）: ").strip()
            idx = int(choice) if choice.isdigit() and 1 <= int(choice) <= len(svgs) else 1
            target = svgs[idx - 1]

    editor = detect_editor(args.tool)
    if not editor:
        print("[错误] 未检测到 Inkscape / Ipe，请安装或设置 CASTEL_INKSCAPE_PATH。", file=sys.stderr)
        return 1

    launch_detached(
        editor,
        target,
        auto_close_on_save=args.close_on_save,
        keep_warm=not args.no_warm,
    )
    print(f"[启动] 已置顶打开: {target}（Ctrl+S 保存刷新预览，Ctrl+W 关闭当前画布回到编辑器）")
    return 0


def cmd_daemon(args: argparse.Namespace) -> int:
    inkscape = find_inkscape_binary()
    if args.action == "status":
        hwnds = find_inkscape_windows_windows(KEEPER_FILENAME, include_hidden=True)
        print(f"Inkscape 后台常驻状态: {'运行中（已隐身预热）' if hwnds else '未启动'}")
        return 0
    if args.action == "start":
        if not inkscape:
            print("[错误] 未检测到 Inkscape。", file=sys.stderr)
            return 1
        caller = get_foreground_hwnd_windows()
        ok = ensure_inkscape_keeper_running(inkscape, wait_hide_sec=8.0)
        if caller:
            force_foreground_windows(caller)
        print("[完成] Inkscape 已在后台隐身预热，后续画图将秒开。" if ok else "[提示] 预热已发起，稍候即就绪。")
        return 0
    if args.action == "stop":
        hwnds = find_inkscape_windows_windows(KEEPER_FILENAME, include_hidden=True)
        for h in hwnds:
            close_window_windows(h)
        print(f"[完成] 已关闭 {len(hwnds)} 个后台预热 Inkscape 窗口。")
        return 0
    return 1


def cmd_crop(args: argparse.Namespace) -> int:
    inkscape = find_inkscape_binary()
    if not inkscape:
        print("[错误] 未检测到 Inkscape，无法执行自动裁边。", file=sys.stderr)
        return 1

    fig_dir, _ = resolve_figure_target(args.dir, args.source_file)
    if args.name:
        raw = args.name if args.name.lower().endswith(".svg") else f"{sanitize_slug(args.name)}.svg"
        target = (fig_dir / raw).resolve()
    else:
        svgs = sorted(fig_dir.glob("*.svg"), key=lambda p: p.stat().st_mtime, reverse=True)
        if not svgs:
            print(f"[提示] 目录 {fig_dir} 中尚无 .svg 文件。", file=sys.stderr)
            return 1
        target = svgs[0]

    if not target.is_file():
        print(f"[错误] 文件不存在: {target}", file=sys.stderr)
        return 1

    res = subprocess.run(
        [
            inkscape,
            str(target),
            "--export-area-drawing",
            "--export-plain-svg",
            f"--export-filename={target}",
        ],
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
    )
    if res.returncode != 0:
        print(f"[错误] Inkscape 裁边失败: {res.stderr}", file=sys.stderr)
        return res.returncode
    print(f"[完成] 已自动裁剪四周空白边距: {target}")
    return 0


def cmd_paste(args: argparse.Namespace) -> int:
    fig_dir, src_path = resolve_figure_target(args.dir, args.source_file)
    raw_name = args.name or f"fig-{dt.datetime.now().strftime('%Y%m%d-%H%M%S')}"
    slug = sanitize_slug(raw_name)

    try:
        saved = save_clipboard_image(fig_dir, slug)
    except (RuntimeError, OSError) as exc:
        print(f"[错误] {exc}", file=sys.stderr)
        return 2

    rel_path = compute_rel_path(saved, src_path)
    caption = args.caption or saved.stem
    snippet = format_incfig(rel_path, caption, saved.stem, width=args.width)
    if args.copy_snippet:
        copy_text_to_clipboard(snippet)
    if not args.snippet_only:
        print(f"[完成] 已保存剪贴板图片到: {saved}")
    print(snippet)
    return 0


def cmd_list(args: argparse.Namespace) -> int:
    fig_dir, _ = resolve_figure_target(args.dir, args.source_file)
    files = sorted(p for p in fig_dir.iterdir() if p.is_file() and p.suffix.lower() in SUPPORTED_IMG_EXTS)
    if not files:
        print(f"目录 {fig_dir} 暂无插图文件。")
        return 0
    for f in files:
        print(f"- {f.name:<32} ({f.stat().st_size} bytes)")
    return 0


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        prog="fig_helper.py",
        description="castel-typst 矢量画图与剪贴板截图插图辅助工具",
    )
    sub = parser.add_subparsers(dest="command", required=True)

    p_create = sub.add_parser("create", help="创建新 Inkscape 矢量画布并打印 #incfig(...) 代码")
    p_create.add_argument("name", nargs="?", default="", help="插图短名（留空按时间戳自动命名）")
    p_create.add_argument("--dir", default="", help="课程 figures/ 目录路径（与 --source-file 二选一）")
    p_create.add_argument("--source-file", default="", help="当前编辑的 .typ 文件路径")
    p_create.add_argument("--caption", default="", help="中文图题")
    p_create.add_argument("--width", default="78%", help="图片宽度（默认 78%%）")
    p_create.add_argument("--open", action="store_true", help="创建后自动置顶唤起 Inkscape / Ipe")
    p_create.add_argument("--close-on-save", action="store_true", help="按 Ctrl+S 保存后自动关闭当前画布（默认遵循 Castel 习惯：Ctrl+S 存盘、Ctrl+W 关窗）")
    p_create.add_argument("--no-warm", action="store_true", help="不保留后台隐身预热 Inkscape 进程")
    p_create.add_argument("--tool", choices=["auto", "inkscape", "ipe", "none"], default="auto")
    p_create.add_argument("--force", action="store_true", help="覆盖已有同名画布")
    p_create.add_argument("--snippet-only", action="store_true", help="仅输出单行 #incfig(...)")
    p_create.add_argument("--copy-snippet", action="store_true", help="将 #incfig(...) 写入剪贴板")
    p_create.set_defaults(func=cmd_create)

    p_edit = sub.add_parser("edit", help="在 Inkscape 中重新打开已有 SVG 插图进行修改")
    p_edit.add_argument("name", nargs="?", default="", help="插图名称（留空则按当前行或最近修改自动选择）")
    p_edit.add_argument("--dir", default="", help="课程 figures/ 目录路径")
    p_edit.add_argument("--source-file", default="", help="当前编辑的 .typ 文件路径")
    p_edit.add_argument("--line", default="", help="当前光标所在行文本（自动提取行内 SVG 路径）")
    p_edit.add_argument("--latest", action="store_true", help="直接打开最近修改的 SVG")
    p_edit.add_argument("--close-on-save", action="store_true", help="按 Ctrl+S 保存后自动关闭当前画布（默认 Ctrl+S 存盘、Ctrl+W 关窗）")
    p_edit.add_argument("--no-warm", action="store_true", help="不保留后台隐身预热 Inkscape 进程")
    p_edit.add_argument("--tool", choices=["auto", "inkscape", "ipe"], default="auto")
    p_edit.set_defaults(func=cmd_edit)

    p_daemon = sub.add_parser("daemon", help="管理 Inkscape 后台隐身预热常驻进程")
    p_daemon.add_argument("action", choices=["start", "stop", "status"], help="start / stop / status")
    p_daemon.set_defaults(func=cmd_daemon)

    p_crop = sub.add_parser("crop", help="调用 Inkscape 自动裁去 SVG 四周空白边距")
    p_crop.add_argument("name", nargs="?", default="", help="插图名称（留空默认裁剪最近修改的 SVG）")
    p_crop.add_argument("--dir", default="", help="课程 figures/ 目录路径")
    p_crop.add_argument("--source-file", default="", help="当前编辑的 .typ 文件路径")
    p_crop.set_defaults(func=cmd_crop)

    p_paste = sub.add_parser("paste", help="保存 PixPin/剪贴板截图或图片文件到 figures/ 并输出 #incfig(...)")
    p_paste.add_argument("--name", default="", help="插图短名（留空按时间戳命名）")
    p_paste.add_argument("--dir", default="", help="课程 figures/ 目录路径")
    p_paste.add_argument("--source-file", default="", help="当前编辑的 .typ 文件路径")
    p_paste.add_argument("--caption", default="", help="中文图题")
    p_paste.add_argument("--width", default="78%", help="图片宽度（默认 78%%）")
    p_paste.add_argument("--snippet-only", action="store_true", help="仅输出单行 #incfig(...)")
    p_paste.add_argument("--copy-snippet", action="store_true", help="将 #incfig(...) 写入剪贴板")
    p_paste.set_defaults(func=cmd_paste)

    p_list = sub.add_parser("list", help="列出 figures/ 目录下的所有插图")
    p_list.add_argument("--dir", default="", help="课程 figures/ 目录路径")
    p_list.add_argument("--source-file", default="", help="当前编辑的 .typ 文件路径")
    p_list.set_defaults(func=cmd_list)

    p_watch = sub.add_parser("_watch-close", help=argparse.SUPPRESS)
    p_watch.add_argument("svg_path")
    p_watch.add_argument("--pid", type=int, default=0)
    p_watch.add_argument("--mtime", type=int, default=0)
    p_watch.add_argument("--caller-hwnd", type=int, default=0)
    p_watch.add_argument("--inkscape", default="")
    p_watch.add_argument("--no-close", action="store_true")
    p_watch.add_argument("--no-warm", action="store_true")
    p_watch.add_argument("--timeout", type=int, default=3600)
    p_watch.set_defaults(func=cmd_watch_close)

    return parser


def main(argv: list[str] | None = None) -> int:
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")
    if hasattr(sys.stderr, "reconfigure"):
        sys.stderr.reconfigure(encoding="utf-8")
    parser = build_parser()
    args = parser.parse_args(argv)
    return args.func(args)


if __name__ == "__main__":
    raise SystemExit(main())
