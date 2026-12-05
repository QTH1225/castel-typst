<#
.SYNOPSIS
    castel-typst Windows + VS Code 一键安装与回滚脚本（JSONC 注释保留 + 自动备份）
.DESCRIPTION
    自动完成：
      1. 安装本地原生扩展 castel-typst.typst-smart-ime（Typst 三模态输入法防抖切换 + Smart Tab + 绘图/截图 + Alt+R 复盘）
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

function Write-Info([string]$Msg) { Write-Host "[castel-typst] $Msg" -ForegroundColor Cyan }
function Write-Ok([string]$Msg) { Write-Host "[OK] $Msg" -ForegroundColor Green }
function Write-Warn([string]$Msg) { Write-Host "[提示] $Msg" -ForegroundColor Yellow }

function ConvertFrom-Jsonc([string]$Raw) {
    $sb = New-Object System.Text.StringBuilder
    $inStr = $false
    $inLine = $false
    $inBlock = $false
    $len = $Raw.Length
    for ($i = 0; $i -lt $len; $i++) {
        $ch = $Raw[$i]
        $next = if ($i + 1 -lt $len) { $Raw[$i + 1] } else { [char]0 }
        if ($inLine) {
            if ($ch -eq "`n") {
                $inLine = $false
                [void]$sb.Append($ch)
            }
            continue
        }
        if ($inBlock) {
            if ($ch -eq "*" -and $next -eq "/") {
                $inBlock = $false
                $i++
            }
            continue
        }
        if ($inStr) {
            [void]$sb.Append($ch)
            if ($ch -eq "\" -and $i + 1 -lt $len) {
                $i++
                [void]$sb.Append($Raw[$i])
            } elseif ($ch -eq '"') {
                $inStr = $false
            }
            continue
        }
        if ($ch -eq '"') {
            $inStr = $true
            [void]$sb.Append($ch)
        } elseif ($ch -eq "/" -and $next -eq "/") {
            $inLine = $true
            $i++
        } elseif ($ch -eq "/" -and $next -eq "*") {
            $inBlock = $true
            $i++
        } else {
            [void]$sb.Append($ch)
        }
    }
    $clean = [regex]::Replace($sb.ToString(), ",(\s*[\}\]])", '$1')
    return ($clean | ConvertFrom-Json)
}

if ($Uninstall) {
    Write-Info "开始卸载 castel-typst 的 VS Code 本地配置..."
    Get-ChildItem -Path $VscodeExtBase -Directory -Filter "castel-typst.typst-smart-ime*" -ErrorAction SilentlyContinue | ForEach-Object {
        Remove-Item -Recurse -Force $_.FullName
        Write-Ok "已移除本地扩展目录: $($_.FullName)"
    }
    $hsnipsDst = Join-Path $HsnipsUserDir "typst.hsnips"
    if (Test-Path $hsnipsDst) {
        if (Test-Path "$hsnipsDst.bak-castel-typst") {
            Copy-Item -Force "$hsnipsDst.bak-castel-typst" $hsnipsDst
            Write-Ok "已从备份恢复: $hsnipsDst"
        } else {
            Remove-Item -Force $hsnipsDst
            Write-Ok "已移除: $hsnipsDst"
        }
    }
    foreach ($f in @($SettingsUser, $KeybindingsUser)) {
        $bak = "$f.bak-castel-typst"
        if (Test-Path $bak) {
            Copy-Item -Force $bak $f
            Write-Ok "已从备份恢复: $f"
        }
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

# 2. 部署 HyperSnips Typst 片段
New-Item -ItemType Directory -Force -Path $HsnipsUserDir | Out-Null
$hsnipsDst = Join-Path $HsnipsUserDir "typst.hsnips"
if ((Test-Path $hsnipsDst) -and -not (Test-Path "$hsnipsDst.bak-castel-typst")) {
    Copy-Item -Force $hsnipsDst "$hsnipsDst.bak-castel-typst"
}
Copy-Item -Force $SnipsSrc $hsnipsDst
Write-Ok "已部署 Typst Snippets -> $hsnipsDst"

# 3. 注释保留方式无损合并 settings.json
New-Item -ItemType Directory -Force -Path $VscodeUserDir | Out-Null
if ((Test-Path $SettingsUser) -and -not (Test-Path "$SettingsUser.bak-castel-typst")) {
    Copy-Item -Force $SettingsUser "$SettingsUser.bak-castel-typst"
    Write-Info "已备份原 settings.json -> $SettingsUser.bak-castel-typst"
}
$repoSettings = Get-Content -Raw -Encoding UTF8 $SettingsSrc | ConvertFrom-Json
$desiredProps = [ordered]@{}
foreach ($prop in $repoSettings.PSObject.Properties) {
    $desiredProps[$prop.Name] = $prop.Value
}
$desiredProps["castelSmartIme.repoRoot"] = $RepoRoot

if (-not (Test-Path $SettingsUser) -or ((Get-Content -Raw -Encoding UTF8 $SettingsUser).Trim().Length -eq 0)) {
    [System.IO.File]::WriteAllText($SettingsUser, ($desiredProps | ConvertTo-Json -Depth 10), $Utf8NoBom)
    Write-Ok "已创建配置 -> $SettingsUser"
} else {
    $rawSettings = Get-Content -Raw -Encoding UTF8 $SettingsUser
    $parsedSettings = ConvertFrom-Jsonc $rawSettings
    $existingNames = @($parsedSettings.PSObject.Properties | ForEach-Object { $_.Name })
    $missingEntries = New-Object System.Collections.ArrayList
    foreach ($k in $desiredProps.Keys) {
        if ($existingNames -notcontains $k) {
            $valJson = ($desiredProps[$k] | ConvertTo-Json -Depth 10)
            $indentedVal = ($valJson -split "`r?`n") -join "`r`n    "
            [void]$missingEntries.Add("    `"$k`": $indentedVal")
        }
    }
    if ($missingEntries.Count -gt 0) {
        $lastBrace = $rawSettings.LastIndexOf("}")
        if ($lastBrace -lt 0) {
            throw "settings.json 格式异常，未找到闭合 }"
        }
        $prefix = $rawSettings.Substring(0, $lastBrace).TrimEnd()
        # 若末尾最后一行非注释且不以逗号/左花括号结尾，补一个逗号
        $needsComma = $false
        $prefixLines = $prefix -split "`r?`n"
        for ($idx = $prefixLines.Length - 1; $idx -ge 0; $idx--) {
            $t = $prefixLines[$idx].Trim()
            if ($t -eq "" -or $t.StartsWith("//")) { continue }
            if (-not $t.EndsWith(",") -and -not $t.EndsWith("{")) {
                $prefixLines[$idx] = $prefixLines[$idx] + ","
                $needsComma = $true
            }
            break
        }
        $prefixFixed = $prefixLines -join "`r`n"
        $blockText = "`r`n    //---------castel-typst 新增配置-----------`r`n" + ($missingEntries -join ",`r`n") + "`r`n}"
        [System.IO.File]::WriteAllText($SettingsUser, $prefixFixed + $blockText, $Utf8NoBom)
        Write-Ok "已无损追加 $($missingEntries.Count) 项配置（保留全部原注释）-> $SettingsUser"
    } else {
        Write-Ok "settings.json 已包含全部 castel-typst 配置，无需重复写入。"
    }
}

# 4. 无损合并 keybindings.json（按 key + command 去重）
if ((Test-Path $KeybindingsUser) -and -not (Test-Path "$KeybindingsUser.bak-castel-typst")) {
    Copy-Item -Force $KeybindingsUser "$KeybindingsUser.bak-castel-typst"
    Write-Info "已备份原 keybindings.json -> $KeybindingsUser.bak-castel-typst"
}
$existingKeys = New-Object System.Collections.ArrayList
if (Test-Path $KeybindingsUser) {
    $rawKb = Get-Content -Raw -Encoding UTF8 $KeybindingsUser
    if ($rawKb.Trim().Length -gt 0) {
        $arr = ConvertFrom-Jsonc $rawKb
        foreach ($item in @($arr)) {
            [void]$existingKeys.Add($item)
        }
    }
}
$repoKeys = Get-Content -Raw -Encoding UTF8 $KeybindingsSrc | ConvertFrom-Json
$addedKeys = 0
foreach ($rk in @($repoKeys)) {
    $exists = $false
    foreach ($ek in $existingKeys) {
        if ($ek.key -eq $rk.key -and $ek.command -eq $rk.command) {
            $exists = $true
            break
        }
    }
    if (-not $exists) {
        [void]$existingKeys.Add($rk)
        $addedKeys++
    }
}
if ($addedKeys -gt 0) {
    [System.IO.File]::WriteAllText($KeybindingsUser, ($existingKeys | ConvertTo-Json -Depth 10), $Utf8NoBom)
    Write-Ok "已追加 $addedKeys 条快捷键 -> $KeybindingsUser"
} else {
    Write-Ok "keybindings.json 已包含全部 castel-typst 快捷键。"
}

# 5. 检测必要依赖与市场扩展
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
