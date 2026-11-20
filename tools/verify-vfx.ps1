param(
    [string]$GodotPath = $env:GODOT_PATH,
    [string[]]$Tests = @(),
    [switch]$SkipImport
)
$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $PSScriptRoot
if (-not $GodotPath) {
    $engineCommand = Get-Command godot, godot4 -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($engineCommand) { $GodotPath = $engineCommand.Source }
}
if (-not $GodotPath -or -not (Test-Path -LiteralPath $GodotPath -PathType Leaf)) {
    throw 'Pass -GodotPath with the Godot 4.7.2 executable path, or set GODOT_PATH.'
}
$enginePath = (Resolve-Path -LiteralPath $GodotPath).Path
$manifest = Get-Content -LiteralPath (Join-Path $repoRoot 'tests/vfx-checks.json') -Raw | ConvertFrom-Json
if ($Tests.Count -eq 0) { $Tests = @($manifest.tests) }
foreach ($testName in $Tests) {
    if ($testName -notin $manifest.tests) { throw "Unknown VFX check: $testName" }
}
$testData = Join-Path $repoRoot '.test-data'
$logRoot = Join-Path $testData 'logs'
New-Item -ItemType Directory -Force -Path $logRoot,(Join-Path $testData 'user'),(Join-Path $testData 'local') | Out-Null
function Invoke-GodotCheck {
    param([string]$Name, [string[]]$EngineArguments, [int]$TimeoutSeconds = 90)
    $processInfo = New-Object System.Diagnostics.ProcessStartInfo
    $processInfo.FileName = $enginePath
    $processInfo.WorkingDirectory = $repoRoot
    $processInfo.Arguments = (($EngineArguments | ForEach-Object { '"' + $_.Replace('"','\"') + '"' }) -join ' ')
    $processInfo.UseShellExecute = $false
    $processInfo.CreateNoWindow = $true
    $processInfo.RedirectStandardOutput = $true
    $processInfo.RedirectStandardError = $true
    $processInfo.EnvironmentVariables['APPDATA'] = Join-Path $testData 'user'
    $processInfo.EnvironmentVariables['LOCALAPPDATA'] = Join-Path $testData 'local'
    $checkProcess = New-Object System.Diagnostics.Process
    $checkProcess.StartInfo = $processInfo
    [void]$checkProcess.Start()
    $outputTask = $checkProcess.StandardOutput.ReadToEndAsync()
    $errorTask = $checkProcess.StandardError.ReadToEndAsync()
    if (-not $checkProcess.WaitForExit($TimeoutSeconds * 1000)) {
        $checkProcess.Kill()
        $checkProcess.WaitForExit()
        $text = $outputTask.Result + $errorTask.Result
        [System.IO.File]::WriteAllText((Join-Path $logRoot "$Name.log"),$text)
        throw "$Name timed out. Inspect .test-data/logs/$Name.log"
    }
    $text = $outputTask.Result + $errorTask.Result
    [System.IO.File]::WriteAllText((Join-Path $logRoot "$Name.log"),$text)
    $exitCode = $checkProcess.ExitCode
    $checkProcess.Dispose()
    if ($exitCode -ne 0 -or $text -match 'SCRIPT ERROR|ERROR:') {
        Write-Host (($text -split "`n" | Select-Object -Last 45) -join "`n")
        throw "$Name failed (exit $exitCode). Inspect .test-data/logs/$Name.log"
    }
    if ($Name -ne 'import' -and $Name -ne 'version' -and $text -notmatch 'PASS:') {
        throw "$Name did not produce a PASS result. Inspect its log."
    }
    Write-Host "PASS $Name"
    return $text
}
$engineVersion = Invoke-GodotCheck -Name 'version' -EngineArguments @('--version')
if ($engineVersion -notmatch ('^' + [regex]::Escape([string]$manifest.godot_version) + '\.')) {
    throw "This snapshot is verified with Godot $($manifest.godot_version). Got: $engineVersion"
}
if (-not $SkipImport) {
    # Batch import does not need Editor plugin UI. Runtime checks below run normally.
    $null = Invoke-GodotCheck -Name 'import' -EngineArguments @('--headless','--path',$repoRoot,'--editor','--recovery-mode','--import','--quit') -TimeoutSeconds 240
}
foreach ($testName in $Tests) {
    $null = Invoke-GodotCheck -Name $testName -EngineArguments @('--headless','--path',$repoRoot,'--script',"res://tests/$testName.gd")
}
Write-Host "$($Tests.Count)/$($Tests.Count) VFX checks passed. Logs: $logRoot"
