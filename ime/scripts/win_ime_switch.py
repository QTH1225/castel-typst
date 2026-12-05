#!/usr/bin/env python3
"""
win_ime_switch.py — Windows 原生 Win32 中英文输入法切换脚本（适配 微信输入法 / 小狼毫 Rime / 微软拼音）

三层自适应策略：
  1. 若系统已安装英文键盘（0x0409），优先使用 WM_INPUTLANGCHANGEREQUEST 直接切换键盘布局（对微信输入法/小狼毫 100% 稳定）；
  2. 否则同时发送 IMC_SETOPENSTATUS + IMC_SETCONVERSIONMODE 到焦点窗口与前台窗口；
  3. 若切换后状态仍停留在目标相反态（常见于未安装美式键盘时的微信输入法 WeType 3.0），
     在等待 Ctrl/Alt 松开后（避免误触 Ctrl+Shift 切输入法）通过 SendInput 安全点按一次 Left Shift。

用法：
  python win_ime_switch.py [get|en|zh|--daemon]
"""

from __future__ import annotations

import ctypes
from ctypes import wintypes
import sys
import time

if sys.platform != "win32":
    raise SystemExit("win_ime_switch.py 仅支持 Windows 平台。")

user32 = ctypes.windll.user32
imm32 = ctypes.windll.imm32

WM_INPUTLANGCHANGEREQUEST = 0x0050
WM_IME_CONTROL = 0x0283
IMC_GETCONVERSIONMODE = 0x0001
IMC_SETCONVERSIONMODE = 0x0002
IMC_GETOPENSTATUS = 0x0005
IMC_SETOPENSTATUS = 0x0006

IME_CMODE_NATIVE = 0x0001
IME_CMODE_CHINESE_DEFAULT = 0x0401  # 中文 + 中文标点

VK_LSHIFT = 0xA0
VK_CONTROL = 0x11
VK_MENU = 0x12
INPUT_KEYBOARD = 1
KEYEVENTF_KEYUP = 0x0002


class GUITHREADINFO(ctypes.Structure):
    _fields_ = [
        ("cbSize", wintypes.DWORD),
        ("flags", wintypes.DWORD),
        ("hwndActive", wintypes.HWND),
        ("hwndFocus", wintypes.HWND),
        ("hwndCapture", wintypes.HWND),
        ("hwndMenuOwner", wintypes.HWND),
        ("hwndMoveSize", wintypes.HWND),
        ("hwndCaret", wintypes.HWND),
        ("rcCaret", wintypes.RECT),
    ]


class KEYBDINPUT(ctypes.Structure):
    _fields_ = [
        ("wVk", wintypes.WORD),
        ("wScan", wintypes.WORD),
        ("dwFlags", wintypes.DWORD),
        ("time", wintypes.DWORD),
        ("dwExtraInfo", ctypes.c_size_t),
    ]


class _INPUT_UNION(ctypes.Union):
    _fields_ = [("ki", KEYBDINPUT), ("padding", ctypes.c_byte * 32)]


class INPUT(ctypes.Structure):
    _fields_ = [("type", wintypes.DWORD), ("u", _INPUT_UNION)]


user32.GetForegroundWindow.restype = wintypes.HWND
user32.GetWindowThreadProcessId.argtypes = [wintypes.HWND, ctypes.POINTER(wintypes.DWORD)]
user32.GetWindowThreadProcessId.restype = wintypes.DWORD
user32.GetGUIThreadInfo.argtypes = [wintypes.DWORD, ctypes.POINTER(GUITHREADINFO)]
user32.GetGUIThreadInfo.restype = wintypes.BOOL
user32.GetKeyboardLayoutList.argtypes = [ctypes.c_int, ctypes.POINTER(ctypes.c_void_p)]
user32.GetKeyboardLayoutList.restype = ctypes.c_int
user32.GetKeyboardLayout.argtypes = [wintypes.DWORD]
user32.GetKeyboardLayout.restype = ctypes.c_void_p
user32.PostMessageW.argtypes = [wintypes.HWND, wintypes.UINT, wintypes.WPARAM, wintypes.LPARAM]
user32.PostMessageW.restype = wintypes.BOOL
user32.SendMessageW.argtypes = [wintypes.HWND, wintypes.UINT, wintypes.WPARAM, wintypes.LPARAM]
user32.SendMessageW.restype = ctypes.c_ssize_t
user32.GetAsyncKeyState.argtypes = [ctypes.c_int]
user32.GetAsyncKeyState.restype = ctypes.c_short
user32.SendInput.argtypes = [wintypes.UINT, ctypes.POINTER(INPUT), ctypes.c_int]
user32.SendInput.restype = wintypes.UINT
imm32.ImmGetDefaultIMEWnd.argtypes = [wintypes.HWND]
imm32.ImmGetDefaultIMEWnd.restype = wintypes.HWND

_last_zh_hkl: int | None = None


def _get_target_hwnds() -> tuple[int, int, int]:
    """返回 (fg_hwnd, focus_hwnd, thread_id)。"""
    fg = user32.GetForegroundWindow() or 0
    if not fg:
        return 0, 0, 0
    tid = user32.GetWindowThreadProcessId(fg, None) or 0
    focus = fg
    if tid:
        gti = GUITHREADINFO()
        gti.cbSize = ctypes.sizeof(GUITHREADINFO)
        if user32.GetGUIThreadInfo(tid, ctypes.byref(gti)) and gti.hwndFocus:
            focus = gti.hwndFocus
    return fg, focus, tid


def _list_hkls() -> list[int]:
    count = user32.GetKeyboardLayoutList(0, None)
    if count <= 0:
        return []
    buf = (ctypes.c_void_p * count)()
    user32.GetKeyboardLayoutList(count, buf)
    return [int(x) for x in buf if x]


def _find_en_and_zh_hkls() -> tuple[int | None, int | None]:
    en_hkl = None
    zh_hkl = None
    for hkl in _list_hkls():
        lang_id = hkl & 0xFFFF
        if lang_id == 0x0409 and en_hkl is None:
            en_hkl = hkl
        elif lang_id == 0x0804 and zh_hkl is None:
            zh_hkl = hkl
    return en_hkl, zh_hkl


def _get_ime_hwnds(fg: int, focus: int) -> list[int]:
    hwnds: list[int] = []
    for h in (focus, fg):
        if h:
            ime = imm32.ImmGetDefaultIMEWnd(h)
            if ime and ime not in hwnds:
                hwnds.append(ime)
    return hwnds


def get_mode() -> str:
    fg, focus, tid = _get_target_hwnds()
    if not fg:
        return "en"
    hkl = int(user32.GetKeyboardLayout(tid) or 0)
    if (hkl & 0xFFFF) == 0x0409:
        return "en"
    for ime in _get_ime_hwnds(fg, focus):
        open_status = user32.SendMessageW(ime, WM_IME_CONTROL, IMC_GETOPENSTATUS, 0)
        if open_status == 0:
            return "en"
        conv_mode = user32.SendMessageW(ime, WM_IME_CONTROL, IMC_GETCONVERSIONMODE, 0)
        return "zh" if (conv_mode & IME_CMODE_NATIVE) else "en"
    return "en"


def _tap_left_shift_safely() -> None:
    """等待 Ctrl / Alt 松开后再轻点一次 Left Shift，避免误触 Ctrl+Shift 切输入法。"""
    deadline = time.monotonic() + 0.28
    while time.monotonic() < deadline:
        ctrl_down = bool(user32.GetAsyncKeyState(VK_CONTROL) & 0x8000)
        alt_down = bool(user32.GetAsyncKeyState(VK_MENU) & 0x8000)
        if not ctrl_down and not alt_down:
            break
        time.sleep(0.015)

    if (user32.GetAsyncKeyState(VK_CONTROL) & 0x8000) or (user32.GetAsyncKeyState(VK_MENU) & 0x8000):
        return

    down = INPUT(type=INPUT_KEYBOARD)
    down.u.ki = KEYBDINPUT(wVk=VK_LSHIFT, wScan=0x2A, dwFlags=0, time=0, dwExtraInfo=0)
    up = INPUT(type=INPUT_KEYBOARD)
    up.u.ki = KEYBDINPUT(wVk=VK_LSHIFT, wScan=0x2A, dwFlags=KEYEVENTF_KEYUP, time=0, dwExtraInfo=0)
    arr = (INPUT * 2)(down, up)
    user32.SendInput(2, arr, ctypes.sizeof(INPUT))


def set_mode(target: str, allow_shift_fallback: bool = True) -> str:
    global _last_zh_hkl
    fg, focus, tid = _get_target_hwnds()
    if not fg:
        return "noop"

    en_hkl, zh_hkl = _find_en_and_zh_hkls()
    cur_hkl = int(user32.GetKeyboardLayout(tid) or 0)
    if (cur_hkl & 0xFFFF) != 0x0409 and cur_hkl:
        _last_zh_hkl = cur_hkl

    # 策略 1：若系统已有美式英文键盘 (0x0409)，直接切换键盘布局（微信输入法 / 小狼毫 100% 稳定）
    if en_hkl is not None:
        if target == "en":
            user32.PostMessageW(focus, WM_INPUTLANGCHANGEREQUEST, 0, en_hkl)
            if focus != fg:
                user32.PostMessageW(fg, WM_INPUTLANGCHANGEREQUEST, 0, en_hkl)
            return "en:hkl"
        if target == "zh":
            dst_hkl = _last_zh_hkl or zh_hkl
            if dst_hkl:
                user32.PostMessageW(focus, WM_INPUTLANGCHANGEREQUEST, 0, dst_hkl)
                if focus != fg:
                    user32.PostMessageW(fg, WM_INPUTLANGCHANGEREQUEST, 0, dst_hkl)
            return "zh:hkl"

    # 策略 2：同时发送 IMC_SETOPENSTATUS 与 IMC_SETCONVERSIONMODE（兼容小狼毫/微软拼音/搜狗）
    ime_hwnds = _get_ime_hwnds(fg, focus)
    before = get_mode()
    if before == target:
        return f"{target}:already"

    for ime in ime_hwnds:
        if target == "en":
            user32.SendMessageW(ime, WM_IME_CONTROL, IMC_SETCONVERSIONMODE, 0)
            user32.SendMessageW(ime, WM_IME_CONTROL, IMC_SETOPENSTATUS, 0)
        elif target == "zh":
            user32.SendMessageW(ime, WM_IME_CONTROL, IMC_SETOPENSTATUS, 1)
            user32.SendMessageW(ime, WM_IME_CONTROL, IMC_SETCONVERSIONMODE, IME_CMODE_CHINESE_DEFAULT)

    # 策略 3：若微信输入法 WeType 忽略了 IMM32 消息且状态仍未变化，安全点按一次 Left Shift
    if allow_shift_fallback:
        time.sleep(0.025)
        after = get_mode()
        if after != target:
            _tap_left_shift_safely()
            return f"{target}:shift"

    return f"{target}:imm32"


def run_daemon() -> int:
    for raw in sys.stdin:
        cmd = raw.strip().lower()
        if not cmd:
            continue
        if cmd == "quit":
            break
        if cmd == "get":
            sys.stdout.write(get_mode() + "\n")
            sys.stdout.flush()
        elif cmd in ("en", "zh"):
            res = set_mode(cmd)
            sys.stdout.write(res + "\n")
            sys.stdout.flush()
        elif cmd == "en_noshift":
            res = set_mode("en", allow_shift_fallback=False)
            sys.stdout.write(res + "\n")
            sys.stdout.flush()
        else:
            sys.stdout.write("err\n")
            sys.stdout.flush()
    return 0


def main(argv: list[str] | None = None) -> int:
    args = argv if argv is not None else sys.argv[1:]
    cmd = args[0].lower() if args else "get"
    if cmd == "--daemon":
        return run_daemon()
    if cmd == "get":
        print(get_mode())
        return 0
    if cmd in ("en", "zh"):
        print(set_mode(cmd))
        return 0
    print("用法: python win_ime_switch.py [get|en|zh|--daemon]", file=sys.stderr)
    return 1


if __name__ == "__main__":
    raise SystemExit(main())
