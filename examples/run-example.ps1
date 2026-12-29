# Usage: .\examples\run-example.ps1 <category/use-case> [-Settings path\to\appsettings.json]
# Ex:    .\examples\run-example.ps1 01-teams/01-teams-bot
# Ex:    .\examples\run-example.ps1 01-teams/01-teams-bot -Settings path\to\appsettings.json
param(
    [Parameter(Mandatory=$true, Position=0)]
    [string]$ExamplePath,

    [Parameter(Mandatory=$false)]
    [string]$Settings = ""
)

$ErrorActionPreference = "Stop"

# A launcher runs from the use case's own folder: a relative -Settings path is made absolute.
if ($Settings) {
    $resolved = Resolve-Path -LiteralPath $Settings -ErrorAction SilentlyContinue
    if ($resolved) { $Settings = $resolved.Path }
}

$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$Launcher = Join-Path $ScriptDir "$ExamplePath/run.cmd"
$ExampleDir = Join-Path $ScriptDir $ExamplePath

if (-not (Test-Path $Launcher)) {
    # A use case without mounts.json ships no launcher: run its crew with the orkeon CLI.
    $TsCrew = Join-Path $ExampleDir "crew/crew.ork.ts"
    if (Test-Path $TsCrew) {
        Write-Host "Running $ExamplePath with the orkeon CLI (TypeScript crew)..."
        & orkeon run $TsCrew @(if ($Settings) { @("--settings", $Settings) })
        exit $LASTEXITCODE
    }
    # A YAML crew keeps its agents/tasks in sibling folders, so its config.yaml
    # is only the crew settings: the runner must be given the DIRECTORY, not the file.
    $YamlCrew = Join-Path $ExampleDir "crew/config.yaml"
    if (Test-Path $YamlCrew) {
        Write-Host "Running $ExamplePath with the orkeon CLI (YAML crew)..."
        if ((Test-Path (Join-Path $ExampleDir "crew/agents") -PathType Container) -or
            (Test-Path (Join-Path $ExampleDir "crew/tasks") -PathType Container)) {
            $YamlCrew = Join-Path $ExampleDir "crew"
        }
        & orkeon run $YamlCrew @(if ($Settings) { @("--settings", $Settings) })
        exit $LASTEXITCODE
    }
    Write-Error "ERROR: neither a launcher nor a crew found under $ExampleDir"
    exit 1
}

Write-Host "Running $ExamplePath through its launcher..."
& $Launcher @(if ($Settings) { @("--settings", $Settings) })
