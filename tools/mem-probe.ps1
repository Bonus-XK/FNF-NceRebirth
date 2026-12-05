# NovaComet Rebirth - Windows memory probe
#
# Usage:
#     pwsh -File tools/mem-probe.ps1 [-Song bopeebo] [-Wait 14]
#
# Boots the debug build, samples the process working set over time, and prints
# a table plus the min/max. This is the Windows counterpart to
# tools/mem-probe.sh (which relies on `ps -o rss`).

param(
    [string]$Song = '',
    [int]$Wait = 16,
    [int]$IntervalMs = 500,
    [switch]$Release
)

$ErrorActionPreference = 'Stop'
$Root = Split-Path -Parent $PSScriptRoot
$BuildDir = if ($Release) { 'export\release\windows' } else { 'export\debug\windows' }
$BinDir = Join-Path $Root "$BuildDir\bin"

if (-not (Test-Path (Join-Path $BinDir 'Funkin.exe'))) {
    throw "No build at $BinDir - run tools/build-windows.ps1 first."
}

Push-Location $BinDir
$args = @()
if ($Song) { $args += "--song=$Song" }

$log = Join-Path $BinDir 'mem-probe.log'
$proc = Start-Process -FilePath '.\Funkin.exe' -ArgumentList $args -PassThru `
    -RedirectStandardOutput $log -RedirectStandardError "$log.err"

$samples = @()
$sw = [System.Diagnostics.Stopwatch]::StartNew()
$hung = $false
try {
    while ($sw.Elapsed.TotalSeconds -lt $Wait) {
        Start-Sleep -Milliseconds $IntervalMs
        if ($proc.HasExited) { $hung = $true; break }
        try {
            $proc.Refresh()
            $samples += [pscustomobject]@{
                t = [math]::Round($sw.Elapsed.TotalSeconds, 1)
                MB = [math]::Round($proc.WorkingSet64 / 1MB, 1)
            }
        } catch { break }
    }
} finally {
    if (-not $proc.HasExited) { Stop-Process -Id $proc.Id -Force }
    Pop-Location
}

if ($hung) {
    Write-Host 'process exited early (crash?) - tail of log:' -ForegroundColor Red
    if (Test-Path $log) { Get-Content $log -Tail 15 }
    exit 1
}

if ($samples.Count -eq 0) { Write-Host 'no samples collected' -ForegroundColor Red; exit 1 }

Write-Host ''
Write-Host ("song:  {0}" -f $(if ($Song) { $Song } else { '(menu / default)' }))
Write-Host ("build: {0}" -f $BuildDir)
Write-Host ''
$samples | Format-Table -AutoSize

$mbs = $samples | ForEach-Object { $_.MB }
$peak = ($mbs | Measure-Object -Maximum).Maximum
$last = $mbs[-1]
Write-Host ("PEAK  {0} MB" -f $peak)
Write-Host ("FINAL {0} MB" -f $last)
