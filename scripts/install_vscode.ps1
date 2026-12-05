<#
.SYNOPSIS
    castel-typst Windows + VS Code 一键安装与回滚脚本（JSONC 注释保留 + 自动备份）
.DESCRIPTION
    自动完成：
      1. 安装本地原生扩展 castel-typst.typst-smart-ime（Typst 三模态输入法防抖切换 + Smart Tab + 绘图/截图）
      2. 部署 Typst HyperSnips 片段（typst.hsnips）
      3. 无损合并 VS Code settings.json（保留原有 JSONC 注释，自动创建 .bak-castel-typst 备份）与 keybindings.json
      4. 检测并可选安装 Tinymist 与 HyperSnips (orangex4.hsnips)
.EXAMPLE
    powershell -ExecutionPolicy Bypass -File scripts\install_vscode.ps1
    powershell -ExecutionPolicy Bypass -File scripts\install_vscode.ps1 -Uninstall
#>

[CmdletBinding()]
param(
    [switch]$Uninstall,
    [switch]$SkipMarketplace
)

$ErrorActionPreference = "Stop"

$RepoRoot = Split-Path -Parent $PSScriptRoot
$ExtSrcDir = Join-Path $RepoRoot "editor\vscode\smart-ime-extension"
$ImeScriptSrc = Join-Path $RepoRoot "ime\scripts\win_ime_switch.py"
$SnipsSrc = Join-Path $RepoRoot "editor\vscode\snippets\typst.hsnips"
$SettingsSrc = Join-Path $RepoRoot "editor\vscode\settings.json"
$KeybindingsSrc = Join-Path $RepoRoot "editor\vscode\keybindings.json"

$VscodeExtBase = Join-Path $env:USERPROFILE ".vscode\extensions"
$VscodeUserDir = Join-Path $env:APPDATA "Code\User"
$HsnipsUserDir = Join-Path $VscodeUserDir "hsnips"
$SettingsUser = Join-Path $VscodeUserDir "settings.json"
$KeybindingsUser = Join-Path $VscodeUserDir "keybindings.json"
$Utf8NoBom = New-Object System.Text.UTF8Encoding($false)
$StatePath = Join-Path $VscodeUserDir ".castel-typst-install.json"
$HsnipsDst = Join-Path $HsnipsUserDir "typst.hsnips"

function Write-Info([string]$Msg) { Write-Host "[castel-typst] $Msg" -ForegroundColor Cyan }
function Write-Ok([string]$Msg) { Write-Host "[OK] $Msg" -ForegroundColor Green }
function Write-Warn([string]$Msg) { Write-Host "[提示] $Msg" -ForegroundColor Yellow }

function Get-JsoncTokens([string]$Text, [switch]$IncludeComments) {
    [regex]::Matches($Text, '//[^\r\n]*|/\*[\s\S]*?\*/|"(?:\\.|[^"\\])*"|[{}\[\]:,]|[^\s"{}\[\]:,/]+|\S') |
        Where-Object { $IncludeComments -or -not ($_.Value.StartsWith('//') -or $_.Value.StartsWith('/*')) }
}

function Get-EntryJson($Tokens, [int]$Start, [int]$End) {
    $parts = for ($i = $Start; $i -lt $End; $i++) {
        if ($Tokens[$i].Value -ne ',' -or $Tokens[$i + 1].Value -notin @('}', ']')) {
            $Tokens[$i].Value
        }
    }
    return ($parts -join ' ')
}

function Read-JsoncDocument([string]$Path, [bool]$IsSettings) {
    $open, $close = if ($IsSettings) { '{', '}' } else { '[', ']' }
    $original = if ([System.IO.File]::Exists($Path)) { [System.IO.File]::ReadAllText($Path) }
    $raw = if ([string]::IsNullOrWhiteSpace($original)) { "$open$close" } else { $original }
    $tokens = @(Get-JsoncTokens $raw)
    $last = $tokens.Count - 1
    if ($last -lt 1 -or $tokens[0].Value -ne $open -or $tokens[$last].Value -ne $close) {
        throw "VS Code 配置格式异常: $Path"
    }

    $start = 1
    $depth = 0
    $entries = @(for ($i = 1; $i -le $last; $i++) {
        $token = $tokens[$i].Value
        if ($depth -eq 0 -and ($token -eq ',' -or $i -eq $last)) {
            if ($i -eq $start) {
                if ($i -eq $last) { break }
                throw "VS Code 配置存在空的条目: $Path"
            }
            $end = $tokens[$i - 1].Index + $tokens[$i - 1].Length
            [pscustomobject]@{
                Start = $tokens[$start].Index
                End = $end
                Comma = if ($i -lt $last) { $tokens[$i].Index } else { -1 }
                Json = Get-EntryJson $tokens $start $i
            }
            $start = $i + 1
        } elseif ($token -in @('{', '[')) {
            $depth++
        } elseif ($token -in @('}', ']')) {
            $depth--
        }
    })
    if ($depth -ne 0) { throw "VS Code 配置括号不匹配: $Path" }
    $body = ($entries | ForEach-Object { $_.Json }) -join ','
    $parsed = ConvertFrom-Json -InputObject ('{"items":' + $open + $body + $close + '}')
    return [pscustomobject]@{
        Path = $Path
        Original = $original
        Raw = $raw
        Close = $tokens[$last].Index
        Entries = $entries
        Items = $parsed.items
    }
}

function Add-JsoncEntries($Document, [string[]]$Entries) {
    $text = $Document.Raw
    $close = $Document.Close
    if ($Document.Entries.Count -gt 0) {
        $last = $Document.Entries[-1]
        if ($last.Comma -lt 0) {
            $text = $text.Insert($last.End, ',')
            $close++
        }
    }
    $newline = if ($text.Contains("`r`n")) { "`r`n" } else { "`n" }
    $block = '    ' + ($Entries -join (',' + $newline + '    ')) + $newline
    $lineStart = $text.LastIndexOf("`n", $close - 1) + 1
    if ([string]::IsNullOrWhiteSpace($text.Substring($lineStart, $close - $lineStart))) {
        return $text.Insert($lineStart, $block)
    }
    return $text.Insert($close, $newline + $block)
}

function Remove-JsoncEntries($Document, [string[]]$Installed) {
    $remaining = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    foreach ($json in $Installed) { [void]$remaining.Add($json) }
    $edits = @()
    $lastKept = $null
    foreach ($entry in $Document.Entries) {
        $length = $entry.End - $entry.Start
        $hasComments = $false
        if ($remaining.Contains($entry.Json)) {
            $hasComments = [bool](Get-JsoncTokens ($Document.Raw.Substring($entry.Start, $length)) -IncludeComments |
                Where-Object { $_.Value.StartsWith('//') -or $_.Value.StartsWith('/*') } | Select-Object -First 1)
        }
        if (-not $hasComments -and $remaining.Remove($entry.Json)) {
            $start = $entry.Start
            $end = $entry.End
            if ($entry.Comma -eq $end) {
                $end++
            } elseif ($entry.Comma -ge 0) {
                $edits += @{ Start = $entry.Comma; Length = 1 }
            }

            $lineStart = $Document.Raw.LastIndexOf("`n", $start - 1) + 1
            $lineEnd = $Document.Raw.IndexOf("`n", $end)
            if ($lineEnd -ge 0 -and [string]::IsNullOrWhiteSpace($Document.Raw.Substring($lineStart, $start - $lineStart)) -and
                [string]::IsNullOrWhiteSpace($Document.Raw.Substring($end, $lineEnd - $end))) {
                $start, $end = $lineStart, ($lineEnd + 1)
            }
            $edits += @{ Start = $start; Length = $end - $start }
        } else {
            $lastKept = $entry
        }
    }
    if ($edits.Count -eq 0) { return $Document.Raw }
    if ($lastKept -and $lastKept.Comma -ge 0 -and $Document.Entries[-1].Comma -lt 0) {
        $edits += @{ Start = $lastKept.Comma; Length = 1 }
    }
    $text = $Document.Raw
    foreach ($edit in ($edits | Sort-Object { $_.Start } -Descending)) {
        $text = $text.Remove($edit.Start, $edit.Length)
    }
    return $text
}

function Write-AtomicFile([string]$Path, [byte[]]$Content) {
    $temp = "$Path.$([guid]::NewGuid()).tmp"
    try {
        [System.IO.File]::WriteAllBytes($temp, $Content)
        if ([System.IO.File]::Exists($Path)) {
            [System.IO.File]::Replace($temp, $Path, [NullString]::Value)
        } else {
            [System.IO.File]::Move($temp, $Path)
        }
    } finally {
        [System.IO.File]::Delete($temp)
    }
}

function Write-JsoncDocument($Document, [string]$Text, [switch]$Backup) {
    if ($Text -ceq $Document.Raw) { return }
    $path = $Document.Path
    $current = if ([System.IO.File]::Exists($path)) { [System.IO.File]::ReadAllText($path) }
    if ($current -cne $Document.Original) { throw "VS Code 配置已从其他位置修改，请重试: $path" }
    if ($Backup -and $null -ne $current -and -not (Test-Path -LiteralPath "$path.bak-castel-typst")) {
        [System.IO.File]::Copy($path, "$path.bak-castel-typst")
    }
    Write-AtomicFile $path ($Utf8NoBom.GetBytes($Text))
    Write-Ok "已更新配置 -> $path"
}

$state = if (Test-Path -LiteralPath $StatePath) {
    Get-Content -Raw -Encoding UTF8 -LiteralPath $StatePath | ConvertFrom-Json
}

if ($Uninstall) {
    Write-Info "开始卸载 castel-typst 的 VS Code 本地配置..."
    if ($state) {
        foreach ($record in @(
            @{ Path = $SettingsUser; IsSettings = $true; Entries = $state.settings },
            @{ Path = $KeybindingsUser; IsSettings = $false; Entries = $state.keybindings }
        )) {
            if ($record.Entries.Count -gt 0 -and (Test-Path -LiteralPath $record.Path)) {
                $document = Read-JsoncDocument $record.Path $record.IsSettings
                $updated = Remove-JsoncEntries $document $record.Entries
                Write-JsoncDocument $document $updated
            }
        }
        if ($state.snippets -and (Test-Path -LiteralPath $HsnipsDst -PathType Leaf)) {
            $currentHash = (Get-FileHash -LiteralPath $HsnipsDst).Hash
            if ($currentHash -eq $state.snippets.installedHash) {
                if ($null -eq $state.snippets.original) {
                    Remove-Item -LiteralPath $HsnipsDst
                } else {
                    Write-AtomicFile $HsnipsDst ([Convert]::FromBase64String($state.snippets.original))
                }
            }
        }
        Remove-Item -LiteralPath $StatePath -Force
    } else {
        Write-Info "未找到逐项安装记录，已保留用户设置、快捷键与 Typst 片段。"
    }
    Get-ChildItem -Path $VscodeExtBase -Directory -Filter "castel-typst.typst-smart-ime-*" -ErrorAction SilentlyContinue | ForEach-Object {
        Remove-Item -Recurse -Force -LiteralPath $_.FullName
        Write-Ok "已移除本地扩展目录: $($_.FullName)"
    }
    Write-Info "卸载完成，请在 VS Code 中执行 Developer: Reload Window。"
    exit 0
}

Write-Info "仓库根目录: $RepoRoot"

# 1. 安装/更新本地原生扩展
$pkg = Get-Content -Raw -Encoding UTF8 (Join-Path $ExtSrcDir "package.json") | ConvertFrom-Json
$extVersion = $pkg.version
$extDst = Join-Path $VscodeExtBase "castel-typst.typst-smart-ime-$extVersion"

New-Item -ItemType Directory -Force -Path $VscodeExtBase | Out-Null
Get-ChildItem -Path $VscodeExtBase -Directory -Filter "castel-typst.typst-smart-ime*" -ErrorAction SilentlyContinue | Where-Object {
    $_.FullName -ne $extDst
} | ForEach-Object {
    Remove-Item -Recurse -Force $_.FullName
}
New-Item -ItemType Directory -Force -Path $extDst | Out-Null
Copy-Item -Force (Join-Path $ExtSrcDir "package.json") $extDst
Copy-Item -Force (Join-Path $ExtSrcDir "extension.js") $extDst
Copy-Item -Force $ImeScriptSrc (Join-Path $extDst "win_ime_switch.py")
Write-Ok "已安装本地扩展 castel-typst.typst-smart-ime v$extVersion -> $extDst"

# 2. 准备 VS Code 配置，只记录本次实际追加的条目
New-Item -ItemType Directory -Force -Path $VscodeUserDir | Out-Null
if (-not $state) {
    $state = [pscustomobject]@{ settings = @(); keybindings = @(); snippets = $null }
}
$settings = Read-JsoncDocument $SettingsUser $true
$keybindings = Read-JsoncDocument $KeybindingsUser $false
$repoSettings = Get-Content -Raw -Encoding UTF8 -LiteralPath $SettingsSrc | ConvertFrom-Json
$repoSettings | Add-Member -Force -NotePropertyName 'castelSmartIme.repoRoot' -NotePropertyValue $RepoRoot
$existingNames = @($settings.Items.PSObject.Properties.Name)
$newSettings = @(foreach ($prop in $repoSettings.PSObject.Properties) {
    if ($existingNames -notcontains $prop.Name) {
        $key = ConvertTo-Json -InputObject $prop.Name -Compress
        $value = ConvertTo-Json -InputObject $prop.Value -Depth 20 -Compress
        "${key}: $value"
    }
})

$repoKeys = Get-Content -Raw -Encoding UTF8 -LiteralPath $KeybindingsSrc | ConvertFrom-Json
$newKeys = @(foreach ($keybinding in $repoKeys) {
    $match = $keybindings.Items | Where-Object {
        $_.key -eq $keybinding.key -and $_.command -eq $keybinding.command
    } | Select-Object -First 1
    if (-not $match) {
        ConvertTo-Json -InputObject $keybinding -Depth 20 -Compress
    }
})

foreach ($entry in $newSettings) {
    $tokens = @(Get-JsoncTokens $entry)
    $state.settings = @($state.settings) + (Get-EntryJson $tokens 0 $tokens.Count)
}
foreach ($entry in $newKeys) {
    $tokens = @(Get-JsoncTokens $entry)
    $state.keybindings = @($state.keybindings) + (Get-EntryJson $tokens 0 $tokens.Count)
}

# 3. 对仍是安装器版本的 HyperSnips 文件执行更新
$snippetHash = (Get-FileHash -LiteralPath $SnipsSrc).Hash
$currentHash = if (Test-Path -LiteralPath $HsnipsDst -PathType Leaf) {
    (Get-FileHash -LiteralPath $HsnipsDst).Hash
}
$writeSnippets = $currentHash -ne $snippetHash -and (
    -not $state.snippets -or $currentHash -eq $state.snippets.installedHash
)
if ($writeSnippets) {
    if (-not $state.snippets) {
        $original = if ($currentHash) { [Convert]::ToBase64String([System.IO.File]::ReadAllBytes($HsnipsDst)) }
        $state.snippets = [pscustomobject]@{ original = $original; installedHash = $snippetHash }
        if ($currentHash -and -not (Test-Path -LiteralPath "$HsnipsDst.bak-castel-typst")) {
            [System.IO.File]::Copy($HsnipsDst, "$HsnipsDst.bak-castel-typst")
        }
    } else {
        $state.snippets.installedHash = $snippetHash
    }
}

# 先保存逐项记录，配置写入中断后仍可执行卸载。
$stateJson = ConvertTo-Json -InputObject $state -Depth 20
Write-AtomicFile $StatePath ($Utf8NoBom.GetBytes($stateJson))
if ($newSettings.Count -gt 0) {
    Write-JsoncDocument $settings (Add-JsoncEntries $settings $newSettings) -Backup
}
if ($newKeys.Count -gt 0) {
    Write-JsoncDocument $keybindings (Add-JsoncEntries $keybindings $newKeys) -Backup
}
if ($writeSnippets) {
    New-Item -ItemType Directory -Force -Path $HsnipsUserDir | Out-Null
    Write-AtomicFile $HsnipsDst ([System.IO.File]::ReadAllBytes($SnipsSrc))
    Write-Ok "已部署 Typst Snippets -> $HsnipsDst"
}

# 4. 检测必要依赖与市场扩展
$codeCmd = Get-Command code -ErrorAction SilentlyContinue
if ($codeCmd -and -not $SkipMarketplace) {
    $installed = (& code --list-extensions) -join "`n"
    foreach ($extId in @("myriad-dreamin.tinymist", "orangex4.hsnips")) {
        if ($installed -notmatch [regex]::Escape($extId)) {
            Write-Info "正在安装 VS Code 依赖扩展: $extId ..."
            & code --install-extension $extId | Out-Null
            Write-Ok "已安装 $extId"
        } else {
            Write-Ok "已检测到扩展: $extId"
        }
    }
} elseif (-not $codeCmd) {
    Write-Warn "未在 PATH 中检测到 code 命令，请手动在 VS Code 商店安装 Tinymist 与 HyperSnips (orangex4.hsnips)。"
}

if (Get-Command typst -ErrorAction SilentlyContinue) {
    Write-Ok "已检测到 Typst CLI: $((& typst --version) -join ' ')"
} else {
    Write-Warn "未检测到 typst CLI（不影响 Tinymist 预览；如需命令行构建可运行 winget install Typst.Typst）。"
}

Write-Host ""
Write-Host "安装全部完成！下一步：" -ForegroundColor Green
Write-Host "  1. 在 VS Code 中按 Ctrl+Shift+P -> 执行 Developer: Reload Window"
Write-Host "  2. 打开 test\snippet-playground.typ，按 Alt+P 开启右侧实时预览即可开始体验"
