<#
.SYNOPSIS
    以實際視窗執行一個 autotest 情境，輸出截圖與紀錄到 .artifacts/<名稱>/。

.DESCRIPTION
    情境腳本是 autotest/<名稱>.gd（繼承 AutoTestScenario，API 見 autotest/_scenario.gd）。
    執行時會跳出遊戲視窗，結束後自動關閉；不能用 headless，否則無法截圖。

    輸出（每次執行前會先清空 .artifacts/<名稱>/）：
      <步驟>.png    情境中每次 screenshot() 的截圖，固定為基準解析度
      result.json   通過與否、失敗訊息、截圖清單、顯示卡、畫面尺寸
      run.log       Godot 的完整輸出

    離開碼：
      0 = 通過
      1 = 情境失敗（斷言失敗、逾時、輸出含 ERROR／WARNING、沒有產生 result.json）
      2 = 環境問題（找不到 Godot、名稱不合法、找不到情境腳本、無法開視窗）

.PARAMETER Name
    情境名稱，即 autotest/ 下的檔名去掉 .gd。只能用小寫英數與底線。

.PARAMETER ScenarioArgs
    傳給情境的額外參數，格式為 --key=value；--autotest-timeout=<秒> 可調整逾時（預設 120 秒）。

.EXAMPLE
    .\tools\run_scenario.ps1 smoke
    .\tools\run_scenario.ps1 selfcheck --mode=hang --autotest-timeout=3
#>
param(
    [Parameter(Mandatory = $true, Position = 0)][string]$Name,
    [Parameter(ValueFromRemainingArguments = $true)][string[]]$ScenarioArgs = @()
)

. (Join-Path $PSScriptRoot '_godot.ps1')

try {
    $null = Get-GodotPath
}
catch {
    Write-Host "[run_scenario] $($_.Exception.Message)"
    exit 2
}

# 名稱會用來組路徑並清空輸出目錄，先擋掉不合法的名稱（規則同 AutoTestScenario.is_valid_name）。
if ($Name -cnotmatch '^[a-z0-9][a-z0-9_]*$') {
    Write-Host "[run_scenario] 情境名稱不合法：「$Name」（只能用小寫英數與底線，且不以底線開頭）"
    exit 2
}
$scriptPath = Join-Path $ProjectRoot "autotest\$Name.gd"
if (-not (Test-Path -LiteralPath $scriptPath)) {
    Write-Host "[run_scenario] 找不到情境腳本：autotest\$Name.gd"
    $available = @(Get-ChildItem -LiteralPath (Join-Path $ProjectRoot 'autotest') -Filter '*.gd' |
            Where-Object { $_.BaseName -notlike '_*' } | ForEach-Object { $_.BaseName })
    Write-Host "[run_scenario] 現有情境：$($available -join '、')"
    exit 2
}

# 情境用到全域類別（AutoTestScenario），需要匯入後的類別快取。
if (-not (Test-Path -LiteralPath (Join-Path $ProjectRoot '.godot'))) {
    Write-Host '[run_scenario] 找不到 .godot/，先執行匯入…'
    $null = Invoke-Godot -GodotArgs @('--headless', '--path', $ProjectRoot, '--import') -Quiet
}

# 清空上一次的輸出，避免看到舊截圖。
$outDir = Join-Path $ProjectRoot ".artifacts\$Name"
if (Test-Path -LiteralPath $outDir) {
    Remove-Item -LiteralPath $outDir -Recurse -Force -Confirm:$false
}
$null = New-Item -ItemType Directory -Force -Path $outDir

$godotArgs = @('--path', $ProjectRoot, '--', "--autotest=$Name") + $ScenarioArgs
$run = Invoke-Godot -GodotArgs $godotArgs

$logPath = Join-Path $outDir 'run.log'
[System.IO.File]::WriteAllLines($logPath, [string[]]$run.Lines, (New-Object System.Text.UTF8Encoding($false)))

Write-Host ''
Write-Host "=== 情境 $Name ==="

$failed = $false

$problems = Get-GodotProblemLines -Lines $run.Lines
if ($problems.Count -gt 0) {
    $failed = $true
    Write-Host "輸出中有 $($problems.Count) 行錯誤或警告："
    $problems | ForEach-Object { Write-Host "    $_" }
}

# 顯示卡：Godot 啟動時印的裝置行（log 可證），加上 result.json 中的類型。
$deviceLine = @($run.Lines | Where-Object { $_ -match 'Using Device #\d+:' }) | Select-Object -First 1
if ($deviceLine) { Write-Host "顯示卡（Godot 啟動訊息）：$($deviceLine.Trim())" }

$resultPath = Join-Path $outDir 'result.json'
$result = $null
if (Test-Path -LiteralPath $resultPath) {
    $result = Get-Content -LiteralPath $resultPath -Raw -Encoding UTF8 | ConvertFrom-Json
}

if ($null -ne $result) {
    $adapter = $result.video_adapter
    Write-Host "顯示卡類型：$($adapter.type)（$($adapter.name)）"
    if ($adapter.type -ne 'discrete') {
        Write-Host '    注意：目前不是獨立顯卡，效能數據不可作為驗收依據。'
    }
    Write-Host "畫面：$($result.viewport_size -join '×')（視窗 $($result.window_size -join '×')）"
    Write-Host "檢查 $($result.check_count) 項，失敗 $(@($result.failures).Count) 項，耗時 $($result.elapsed_sec) 秒"
    foreach ($failure in @($result.failures)) {
        Write-Host "    失敗：$failure"
    }
    Write-Host "截圖 $(@($result.screenshots).Count) 張："
    foreach ($shot in @($result.screenshots)) {
        $shotPath = Join-Path $outDir $shot.file
        if (Test-Path -LiteralPath $shotPath) {
            Write-Host "    $shotPath（$($shot.width)×$($shot.height)）"
        }
        else {
            $failed = $true
            Write-Host "    $shotPath（檔案不存在）"
        }
    }
    if (-not $result.passed) { $failed = $true }
}
Write-Host "紀錄：$logPath"

if ($run.ExitCode -eq 2) {
    Write-Host '[run_scenario] 無法執行（環境問題，見上方 [AutoTest] 訊息）'
    exit 2
}
if ($null -eq $result) {
    Write-Host '[run_scenario] 失敗：沒有產生 result.json（情境沒有正常結束）'
    exit 1
}
if ($run.ExitCode -ne 0) {
    Write-Host "[run_scenario] 失敗：離開碼 $($run.ExitCode)"
    exit 1
}
if ($failed) {
    Write-Host '[run_scenario] 失敗'
    exit 1
}
Write-Host '[run_scenario] 通過'
exit 0
