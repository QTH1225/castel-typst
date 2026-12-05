<#
.SYNOPSIS
    一键运行 castel-typst 全部自动化测试并生成示例 PDF（test/output/）。
#>
$ErrorActionPreference = "Stop"

$repoRoot = Split-Path -Parent $PSScriptRoot
Push-Location $repoRoot
try {
    python test/test_workflow.py
    if ($LASTEXITCODE -ne 0) {
        exit $LASTEXITCODE
    }
} finally {
    Pop-Location
}
