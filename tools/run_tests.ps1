<#
.SYNOPSIS
    以 headless 執行 GUT 單元與整合測試。

.DESCRIPTION
    測試目錄與選項在專案根目錄的 .gutconfig.json。
    離開碼：0 = 全數通過；1 = 有測試失敗、有 pending／risky、或沒有任何測試被執行；2 = 環境問題。

.PARAMETER Select
    只執行檔名包含此字串的測試腳本，例如 -Select formulas。

.EXAMPLE
    .\tools\run_tests.ps1
    .\tools\run_tests.ps1 -Select formulas
#>
param(
    [string]$Select = ''
)

. (Join-Path $PSScriptRoot '_godot.ps1')

try {
    $null = Get-GodotPath
}
catch {
    Write-Host "[run_tests] $($_.Exception.Message)"
    exit 2
}

# GUT 需要匯入後的類別快取；全新 clone 還沒有 .godot/ 時先匯入一次。
if (-not (Test-Path -LiteralPath (Join-Path $ProjectRoot '.godot'))) {
    Write-Host '[run_tests] 找不到 .godot/，先執行匯入…'
    $null = Invoke-Godot -GodotArgs @('--headless', '--path', $ProjectRoot, '--import') -Quiet
}

$gutArgs = @(
    '--headless', '--path', $ProjectRoot,
    '-s', 'addons/gut/gut_cmdln.gd',
    '-gexit', '-gdisable_colors'
)
if ($Select) { $gutArgs += "-gselect=$Select" }

$result = Invoke-Godot -GodotArgs $gutArgs

# GUT 在某些啟動失敗（類別未匯入、主迴圈未啟動）與「沒有任何測試被執行」時仍回傳 0，
# 所以除了離開碼，還要求輸出中出現全數通過的結語。
$allPassed = @($result.Lines | Where-Object { $_ -match 'All tests passed!' }).Count -gt 0

# 實測（GUT 9.7.1）：測試檔有語法或型別錯誤時，GUT 只印警告並略過該檔，其餘測試照跑、離開碼仍是 0。
# 被略過的測試等於沒跑，所以這裡視為失敗。
$notLoaded = @($result.Lines | Where-Object {
        $_ -match 'Parse Error:|Failed to load script|Ignoring script '
    })

if ($result.ExitCode -ne 0) {
    Write-Host "[run_tests] 失敗：GUT 離開碼 $($result.ExitCode)"
    exit 1
}
if ($notLoaded.Count -gt 0) {
    Write-Host '[run_tests] 失敗：有測試檔無法載入而被略過：'
    $notLoaded | ForEach-Object { Write-Host "    $_" }
    exit 1
}
if (-not $allPassed) {
    Write-Host '[run_tests] 失敗：輸出中沒有「All tests passed!」（沒有測試被執行、有 pending／risky，或 GUT 未正常啟動）'
    exit 1
}

Write-Host '[run_tests] 全數通過'
exit 0
