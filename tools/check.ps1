<#
.SYNOPSIS
    提交前的完整檢查：匯入 → 啟動 → 格式 → lint → 測試。

.DESCRIPTION
    每一步都會執行（前面失敗也不中斷），最後列出各步驟結果。
    離開碼：0 = 全綠；1 = 至少一步失敗；2 = 環境問題（找不到 Godot 或 gdtoolkit）。

    匯入與啟動兩步只要輸出中出現 ERROR 或 WARNING 就算失敗，
    對應 docs/design/06-acceptance.md 第 1 節的「乾淨啟動」。

.EXAMPLE
    .\tools\check.ps1
#>

. (Join-Path $PSScriptRoot '_godot.ps1')

try {
    $null = Get-GodotPath
}
catch {
    Write-Host "[check] $($_.Exception.Message)"
    exit 2
}
foreach ($tool in @('gdformat', 'gdlint')) {
    if (-not (Get-Command $tool -ErrorAction SilentlyContinue)) {
        Write-Host "[check] 找不到 $tool；請執行 pip install gdtoolkit==4.5.0"
        exit 2
    }
}
if (-not (Get-Command 'node' -ErrorAction SilentlyContinue)) {
    Write-Host '[check] 找不到 node（調參工作台的測試要用）'
    exit 2
}

$results = New-Object 'System.Collections.Generic.List[object]'

function Add-StepResult {
    param([string]$Name, [bool]$Passed, [string]$Detail = '')
    $results.Add([pscustomobject]@{ Name = $Name; Passed = $Passed; Detail = $Detail })
}

function Invoke-GodotStep {
    # 執行一次 Godot，離開碼非零或輸出含錯誤／警告都算失敗。
    param([string]$Name, [string[]]$GodotArgs)
    Write-Host ''
    Write-Host "=== $Name ==="
    $run = Invoke-Godot -GodotArgs $GodotArgs -Quiet
    $problems = Get-GodotProblemLines -Lines $run.Lines
    $problems | ForEach-Object { Write-Host $_ }
    Write-Host "（共 $($run.Lines.Count) 行輸出，$($problems.Count) 行錯誤或警告）"
    if ($run.ExitCode -ne 0) {
        Add-StepResult -Name $Name -Passed $false -Detail "離開碼 $($run.ExitCode)"
    }
    elseif ($problems.Count -gt 0) {
        Add-StepResult -Name $Name -Passed $false -Detail "$($problems.Count) 行錯誤或警告"
    }
    else {
        Add-StepResult -Name $Name -Passed $true
    }
}

function Invoke-ToolStep {
    # 在專案根目錄執行 gdtoolkit 的工具（設定檔 gdlintrc／gdformatrc 從目前目錄讀取）。
    param([string]$Name, [string]$Command, [string[]]$ToolArgs)
    Write-Host ''
    Write-Host "=== $Name ==="
    $ErrorActionPreference = 'Continue'
    Push-Location -LiteralPath $ProjectRoot
    try {
        & $Command @ToolArgs 2>&1 | ForEach-Object { Write-Host "$_" }
        $code = $LASTEXITCODE
    }
    finally {
        Pop-Location
    }
    if ($code -eq 0) {
        Add-StepResult -Name $Name -Passed $true
    }
    else {
        Add-StepResult -Name $Name -Passed $false -Detail "離開碼 $code"
    }
}

Invoke-GodotStep -Name '匯入檢查' -GodotArgs @('--headless', '--path', $ProjectRoot, '--import')
Invoke-GodotStep -Name '啟動檢查' -GodotArgs @('--headless', '--path', $ProjectRoot, '--quit')
Invoke-ToolStep -Name '格式檢查 (gdformat)' -Command 'gdformat' -ToolArgs @('--check', '.')
Invoke-ToolStep -Name 'lint (gdlint)' -Command 'gdlint' -ToolArgs @('.')
# 調參指南：docs/BALANCE_GUIDE.md 是不是最新（改了 schema 或資料的結構要重跑 gen_balance_guide.gd）。
Invoke-GodotStep -Name '調參指南' -GodotArgs @('--headless', '--path', $ProjectRoot, '--script', 'res://tools/gen_balance_guide.gd', '--', '--check=1')
# 調參工作台：黃金向量是不是最新（改了公式程式要重跑 build_workbench.gd）、JS 公式鏡像與匯出的測試。
Invoke-GodotStep -Name '工作台黃金向量' -GodotArgs @('--headless', '--path', $ProjectRoot, '--script', 'res://tools/build_workbench.gd', '--', '--check=1')
Invoke-ToolStep -Name '工作台測試 (node)' -Command 'node' -ToolArgs @('tools/workbench/test_wb.js')

Write-Host ''
Write-Host '=== 測試 (GUT) ==='
& (Join-Path $PSScriptRoot 'run_tests.ps1')
$testCode = $LASTEXITCODE
if ($testCode -eq 0) {
    Add-StepResult -Name '測試 (GUT)' -Passed $true
}
else {
    Add-StepResult -Name '測試 (GUT)' -Passed $false -Detail "離開碼 $testCode"
}

Write-Host ''
Write-Host '=== 檢查結果 ==='
$failed = 0
foreach ($r in $results) {
    if ($r.Passed) {
        Write-Host "  [通過] $($r.Name)"
    }
    else {
        $failed += 1
        Write-Host "  [失敗] $($r.Name)：$($r.Detail)"
    }
}

if ($failed -gt 0) {
    Write-Host "[check] $failed 個步驟失敗"
    exit 1
}
Write-Host '[check] 全綠'
exit 0
