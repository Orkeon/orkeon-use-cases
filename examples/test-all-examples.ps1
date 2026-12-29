# test-all-examples.ps1
# Automated test runner for every Orkeon example (YAML crews and .ork.ts crews alike)
#
# Usage:
#   .\examples\test-all-examples.ps1                    # Test all examples
#   .\examples\test-all-examples.ps1 -Category 01       # Test only category 01
#   .\examples\test-all-examples.ps1 -Example 01-teams/01-teams-bot  # Single example
#   .\examples\test-all-examples.ps1 -Level load         # Offline validation, no LLM call (default)
#   .\examples\test-all-examples.ps1 -Level run          # Full crew execution (slow)
#   .\examples\test-all-examples.ps1 -TimeoutSeconds 300  # Custom timeout per example
#   .\examples\test-all-examples.ps1 -Settings path\to\appsettings.json

param(
    [string]$Category = "",
    [string]$Example = "",
    [ValidateSet("load", "run")]
    [string]$Level = "load",
    [int]$TimeoutSeconds = 180,
    [string]$Settings = "",
    [switch]$StopOnError,
    [switch]$Verbose
)

$ErrorActionPreference = "Continue"
$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$RepoRoot = Split-Path -Parent $ScriptDir
$ReportDir = Join-Path $ScriptDir "test-reports"
$Timestamp = Get-Date -Format "yyyy-MM-dd_HHmmss"
$ReportPath = Join-Path $ReportDir "test-report-$Timestamp.md"

# A launcher runs from the use case's own folder: a relative -Settings path is made absolute.
if ($Settings) {
    $resolved = Resolve-Path -LiteralPath $Settings -ErrorAction SilentlyContinue
    if ($resolved) { $Settings = $resolved.Path }
}

# ============================================================
# Step 1: Discover examples
# ============================================================
$exampleDirs = @()

if ($Example) {
    # Single example mode: a crew is declared either in YAML or in TypeScript.
    $exampleDir = Join-Path $ScriptDir $Example
    if (-not ((Test-Path (Join-Path $exampleDir "crew\crew.ork.ts")) -or
              (Test-Path (Join-Path $exampleDir "crew\config.yaml")))) {
        Write-Host "ERROR: no crew found under $exampleDir\crew" -ForegroundColor Red
        exit 1
    }
    $exampleDirs += $Example
}
else {
    # Discover all examples (or by category). An example is a folder holding a crew
    # definition in crew\: crew.ork.ts (TypeScript crews) or config.yaml (YAML crews).
    $searchPath = $ScriptDir
    $crewFiles = @(
        Get-ChildItem -Path $searchPath -Filter "crew.ork.ts" -Recurse -File
        Get-ChildItem -Path $searchPath -Filter "config.yaml" -Recurse -File
    ) | Where-Object { $_.Directory.Name -eq "crew" }
    $excluded = "(^|[\\/])(\.vs|\.orkeon|bin|obj|node_modules)([\\/]|$)"
    $exampleDirs = @(
        $crewFiles |
            ForEach-Object { $_.Directory.Parent.FullName.Substring($searchPath.Length).TrimStart("\", "/") } |
            Where-Object { $_ -and $_ -notmatch $excluded } |
            Where-Object { -not $Category -or $_.StartsWith($Category) } |
            Sort-Object -Unique
    )
}

$total = $exampleDirs.Count
Write-Host "`n=== Testing $total examples (level: $Level, timeout: ${TimeoutSeconds}s) ===`n" -ForegroundColor Cyan

# ============================================================
# Step 2: Run tests
# ============================================================
$results = @()
$passed = 0
$failed = 0
$index = 0

foreach ($example in $exampleDirs) {
    $index++
    $exampleDir = Join-Path $ScriptDir $example
    $configPath = Join-Path $exampleDir "crew\crew.ork.ts"

    # A TypeScript crew declares itself in one entry file, run and validated through
    # the orkeon CLI whatever the category.
    if (-not (Test-Path $configPath)) {
        $configPath = Join-Path $exampleDir "crew\config.yaml"
        # A multi-file crew keeps its agents/tasks in sibling folders, so its config.yaml
        # is only the crew settings: the runner must be given the DIRECTORY, not the file.
        if ((Test-Path (Join-Path $exampleDir "crew\agents") -PathType Container) -or
            (Test-Path (Join-Path $exampleDir "crew\tasks") -PathType Container)) {
            $configPath = Join-Path $exampleDir "crew"
        }
    }

    Write-Host "[$index/$total] $example " -NoNewline

    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    $status = "UNKNOWN"
    $errorMsg = ""
    $warnings = @()

    try {
        # A use case with mounts.json ships its own launcher (run.cmd, derived from it): it
        # carries the mount points, and the team's settings file when it exists. Without one,
        # the crew runs on the `orkeon` CLI (the definition passed positionally after the
        # `run` verb; TS crews carry their own tools).
        $launcher = Join-Path $exampleDir "run.cmd"
        if (Test-Path $launcher) {
            # A batch file is started through cmd.exe, from the use case's own folder.
            $exe = "cmd.exe"
            $runArgs = @("/c", "run.cmd")
            $workDir = $exampleDir
        }
        else {
            $exe = "orkeon"
            $runArgs = @("run", $configPath)
            $workDir = $RepoRoot
        }
        # Level `load` = config parses and agents/tasks/tools resolve, no LLM call and
        # no network: `orkeon run --validate` does exactly that in ~2s and exits
        # non-zero on a broken config.
        if ($Level -eq "load") { $runArgs += "--validate" }
        if ($Settings) {
            $runArgs += "--settings"
            $runArgs += $Settings
        }

        $proc = Start-Process -FilePath $exe `
            -ArgumentList $runArgs `
            -WorkingDirectory $workDir `
            -NoNewWindow -PassThru `
            -RedirectStandardOutput "$env:TEMP\orkeon-stdout-$index.txt" `
            -RedirectStandardError "$env:TEMP\orkeon-stderr-$index.txt"

        $exited = $proc.WaitForExit($TimeoutSeconds * 1000)
        $sw.Stop()

        $stdout = if (Test-Path "$env:TEMP\orkeon-stdout-$index.txt") { Get-Content "$env:TEMP\orkeon-stdout-$index.txt" -Raw } else { "" }
        $stderr = if (Test-Path "$env:TEMP\orkeon-stderr-$index.txt") { Get-Content "$env:TEMP\orkeon-stderr-$index.txt" -Raw } else { "" }
        $combined = "$stdout`n$stderr"

        # Extract warnings
        $warnings = @($combined -split "`n" | Where-Object { $_ -match "warn:" } | ForEach-Object { $_.Trim() })

        if (-not $exited) {
            # Timeout — the launcher runs under cmd.exe, so its whole tree is killed.
            try { & taskkill.exe /PID $proc.Id /T /F 2>&1 | Out-Null } catch {}
            $status = "TIMEOUT"
            $errorMsg = "Killed after ${TimeoutSeconds}s"
            $failed++
        }
        elseif ($proc.ExitCode -eq 0) {
            $status = "PASS"
            $passed++
        }
        elseif ($combined -match "Successfully created crew") {
            # Crew loaded but execution failed (e.g., LLM issue)
            if ($Level -eq "load") {
                $status = "PASS"
                $passed++
            } else {
                $status = "FAIL"
                # Extract the exception message
                $errorMsg = ($combined -split "`n" | Where-Object { $_ -match "fail:|Exception|Error" } | Select-Object -First 3) -join "; "
                $failed++
            }
        }
        else {
            $status = "FAIL"
            $errorMsg = ($combined -split "`n" | Where-Object { $_ -match "fail:|Exception|Error|ERROR" } | Select-Object -First 3) -join "; "
            $failed++
        }

        # Cleanup temp files
        Remove-Item "$env:TEMP\orkeon-stdout-$index.txt" -ErrorAction SilentlyContinue
        Remove-Item "$env:TEMP\orkeon-stderr-$index.txt" -ErrorAction SilentlyContinue
    }
    catch {
        $sw.Stop()
        $status = "ERROR"
        $errorMsg = $_.Exception.Message
        $failed++
    }

    $duration = $sw.Elapsed.TotalSeconds.ToString("F1")

    # Color-coded output
    $color = switch ($status) {
        "PASS"    { "Green" }
        "FAIL"    { "Red" }
        "TIMEOUT" { "Yellow" }
        "ERROR"   { "Magenta" }
        default   { "Gray" }
    }
    Write-Host "$status (${duration}s)" -ForegroundColor $color

    if ($warnings.Count -gt 0 -and $Verbose) {
        foreach ($w in $warnings) {
            Write-Host "  WARN: $w" -ForegroundColor DarkYellow
        }
    }
    if ($errorMsg -and ($status -ne "PASS")) {
        Write-Host "  $errorMsg" -ForegroundColor DarkRed
    }

    $results += [PSCustomObject]@{
        Index    = $index
        Example  = $example
        Status   = $status
        Duration = $duration
        Warnings = $warnings.Count
        Error    = $errorMsg
    }

    if ($StopOnError -and ($status -ne "PASS")) {
        Write-Host "`nStopping on first error (-StopOnError)" -ForegroundColor Yellow
        break
    }
}

# ============================================================
# Step 3: Summary
# ============================================================
Write-Host "`n$("=" * 60)" -ForegroundColor Cyan
Write-Host "RESULTS: $passed passed, $failed failed / $total total" -ForegroundColor $(if ($failed -eq 0) { "Green" } else { "Red" })
Write-Host "$("=" * 60)`n" -ForegroundColor Cyan

# ============================================================
# Step 4: Generate Markdown report
# ============================================================
if (-not (Test-Path $ReportDir)) { New-Item -ItemType Directory -Path $ReportDir | Out-Null }

$report = @"
# Orkeon Examples Test Report

- **Date**: $(Get-Date -Format "yyyy-MM-dd HH:mm:ss")
- **Level**: ``$Level``
- **Model**: the one the settings file declares
- **Timeout**: ${TimeoutSeconds}s per example
- **Results**: $passed passed, $failed failed / $total total

## Summary by Category

| Category | Passed | Failed | Total |
|----------|--------|--------|-------|
"@

# Group by category
$grouped = $results | Group-Object { ($_.Example -split "[/\\]")[0] }
foreach ($g in $grouped | Sort-Object Name) {
    $catPassed = ($g.Group | Where-Object { $_.Status -eq "PASS" }).Count
    $catFailed = ($g.Group | Where-Object { $_.Status -ne "PASS" }).Count
    $catTotal = $g.Group.Count
    $icon = if ($catFailed -eq 0) { "OK" } else { "FAIL" }
    $report += "| $($g.Name) | $catPassed | $catFailed | $catTotal |`n"
}

$report += @"

## Detailed Results

| # | Example | Status | Duration | Warnings | Error |
|---|---------|--------|----------|----------|-------|
"@

foreach ($r in $results) {
    $statusIcon = switch ($r.Status) {
        "PASS"    { "PASS" }
        "FAIL"    { "FAIL" }
        "TIMEOUT" { "TIMEOUT" }
        "ERROR"   { "ERROR" }
        default   { "?" }
    }
    $errorTrunc = if ($r.Error.Length -gt 80) { $r.Error.Substring(0, 80) + "..." } else { $r.Error }
    $errorTrunc = $errorTrunc -replace "\|", "/"  # Escape pipes for markdown
    $report += "| $($r.Index) | ``$($r.Example)`` | $statusIcon | $($r.Duration)s | $($r.Warnings) | $errorTrunc |`n"
}

$report | Set-Content -Path $ReportPath -Encoding UTF8
Write-Host "Report saved to: $ReportPath" -ForegroundColor Cyan

# Exit code
if ($failed -gt 0) { exit 1 } else { exit 0 }
