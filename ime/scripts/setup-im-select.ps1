<#
.SYNOPSIS
    检测 Windows 环境下 im-select.exe 与中英文输入法 ID，辅助配置 castel-typst。
.EXAMPLE
    .\ime\scripts\setup-im-select.ps1
    .\ime\scripts\setup-im-select.ps1 -TestSwitch -EnId 1033 -ZhId 2052
#>
param(
    [switch]$TestSwitch,
    [string]$EnId = "1033",
    [string]$ZhId = "2052"
)

$ErrorActionPreference = "Stop"

Write-Host "=== castel-typst Windows IME 环境诊断 ===" -ForegroundColor Cyan

# 1. 检查系统已安装的键盘语言列表
Write-Host "`n[1/3] 当前 Windows 语言列表：" -ForegroundColor Yellow
try {
    $langs = Get-WinUserLanguageList
    foreach ($lang in $langs) {
        Write-Host ("  - {0} ({1})  InputMethodTips: {2}" -f $lang.LanguageTag, $lang.LocalizedName, ($lang.InputMethodTips -join ", "))
    }
    $hasEn = $langs | Where-Object { $_.LanguageTag -like "en-*" }
    if (-not $hasEn) {
        Write-Warning "未检测到独立英文键盘（如 en-US）。建议在 Windows 设置中添加 English (United States)，否则 im-select 无法在微软拼音内部切换中英模式。"
    }
} catch {
    Write-Warning "无法读取 Get-WinUserLanguageList：$($_.Exception.Message)"
}

# 2. 检查 im-select.exe 是否在 PATH 中
Write-Host "`n[2/3] 检测 im-select.exe：" -ForegroundColor Yellow
$cmd = Get-Command "im-select.exe" -ErrorAction SilentlyContinue
if (-not $cmd) {
    $cmd = Get-Command "im-select" -ErrorAction SilentlyContinue
}

if (-not $cmd) {
    Write-Host "  [未安装] 未在 PATH 中找到 im-select.exe。" -ForegroundColor Red
    Write-Host "  安装指引："
    Write-Host "    1. 前往 https://github.com/daipeihust/im-select/tree/master/win/out/x64 下载 im-select.exe"
    Write-Host "    2. 将其放入 PATH 目录（或放入本仓库 ime\bin\ 并将该目录加入环境变量）"
    exit 1
}

Write-Host ("  [已找到] {0}" -f $cmd.Source) -ForegroundColor Green

# 3. 查询当前输入法 ID
Write-Host "`n[3/3] 查询当前激活输入法 ID：" -ForegroundColor Yellow
$currentId = (& $cmd.Source).Trim()
Write-Host ("  当前输入法 ID = {0}" -f $currentId) -ForegroundColor Green
Write-Host "  提示：分别切换到英文键盘和中文输入法各运行一次本脚本，即可确认 EnId / ZhId。"

if ($TestSwitch) {
    Write-Host "`n[测试切换] 切至英文 ($EnId) -> 停顿 1 秒 -> 切回中文 ($ZhId)..." -ForegroundColor Cyan
    & $cmd.Source $EnId
    Start-Sleep -Seconds 1
    $afterEn = (& $cmd.Source).Trim()
    & $cmd.Source $ZhId
    Start-Sleep -Seconds 1
    $afterZh = (& $cmd.Source).Trim()
    Write-Host ("  切换结果: EN={0}, ZH={1}" -f $afterEn, $afterZh)
    # 恢复原状态
    if ($currentId) {
        & $cmd.Source $currentId
    }
}

Write-Host "`n推荐填入 Neovim 配置：" -ForegroundColor Cyan
Write-Host ("  ime = {{ enabled = true, switch_in_math = true, en = `"{0}`", zh = `"{1}`" }}" -f $EnId, $ZhId)
