# 共用函式：由 tools/ 下的其他腳本以 dot-source 載入，不直接執行。
#
# 注意：tools/*.ps1 一律存成「UTF-8 含 BOM」。Windows PowerShell 5.1 會把沒有 BOM 的
# 腳本當成系統 ANSI 編碼（繁中為 Big5）讀取，中文字串會變亂碼。

$script:ProjectRoot = Split-Path -Parent $PSScriptRoot
$script:DefaultGodot = 'D:\godot\Godot_v4.7.2-stable_win64_console.exe'

# Godot 輸出中代表錯誤或警告的行首（含 push_error／push_warning 產生的 USER 前綴）。
$script:GodotProblemPattern = '^\s*(USER )?(SCRIPT ERROR|ERROR|WARNING):'

function Get-GodotPath {
    # 可用環境變數 GODOT_BIN 覆寫 Godot 執行檔位置。
    $godot = $script:DefaultGodot
    if ($env:GODOT_BIN) { $godot = $env:GODOT_BIN }
    if (-not (Test-Path -LiteralPath $godot)) {
        throw "找不到 Godot 執行檔：$godot（可用環境變數 GODOT_BIN 指定）"
    }
    return $godot
}

function Invoke-Godot {
    # 執行 Godot，邊跑邊顯示輸出，並回傳 ExitCode 與所有輸出行（stdout 與 stderr 合併）。
    # -Quiet：不即時顯示（匯入的進度訊息有數百行），由呼叫端自行決定要印什麼。
    param(
        [Parameter(Mandatory = $true)][string[]]$GodotArgs,
        [switch]$Quiet
    )

    $godot = Get-GodotPath
    $lines = New-Object 'System.Collections.Generic.List[string]'

    # 5.1 會把原生程式的 stderr 包成 ErrorRecord；設為 Continue 才不會中斷，再轉回字串。
    $ErrorActionPreference = 'Continue'
    # Godot 以 UTF-8 輸出；不改主控台編碼的話，中文訊息會被當成 Big5 解碼。
    $oldEncoding = [Console]::OutputEncoding
    try {
        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
        & $godot @GodotArgs 2>&1 | ForEach-Object {
            $line = "$_"
            if (-not $Quiet) { Write-Host $line }
            $lines.Add($line)
        }
        $exitCode = $LASTEXITCODE
    }
    finally {
        [Console]::OutputEncoding = $oldEncoding
    }

    return [pscustomobject]@{ ExitCode = $exitCode; Lines = $lines }
}

function Get-GodotProblemLines {
    # 從輸出行中挑出錯誤與警告。
    param([string[]]$Lines)
    return @($Lines | Where-Object { $_ -match $script:GodotProblemPattern })
}
