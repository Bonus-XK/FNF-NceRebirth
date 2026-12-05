# NovaComet Rebirth - Windows build/setup script (PowerShell)
#
# Usage (from the repo root):
#     pwsh -File tools/build-windows.ps1                 # debug build + run
#     pwsh -File tools/build-windows.ps1 -Release        # release build
#     pwsh -File tools/build-windows.ps1 -SetupOnly      # just install deps
#
# Mirrors tools/setup-haxelib.sh + tools/build-mac.sh but for this machine's
# toolchain: Haxe 4.2.5 / Neko 2.3 / MSVC (VS BuildTools), project-local
# .haxelib so the machine-wide pointers are never mutated.
#
# Environment overrides: NC_HAXE_DIR, NC_NEKO_DIR, NC_HAXELIB_SRC.

param(
    [switch]$Release,
    [switch]$SetupOnly,
    [switch]$Clean
)

$ErrorActionPreference = 'Stop'

$Root = Split-Path -Parent $PSScriptRoot
Set-Location $Root

# ---------------------------------------------------------------- toolchain
$HaxeDir  = if ($env:NC_HAXE_DIR) { $env:NC_HAXE_DIR } else { $null }
$NekoDir  = if ($env:NC_NEKO_DIR) { $env:NC_NEKO_DIR } else { 'C:\Users\Administrator\tools\neko\neko-2.3.0-win64' }
$HaxeLibSource = if ($env:NC_HAXELIB_SRC) { $env:NC_HAXELIB_SRC } else { 'C:\Users\Administrator\haxelib' }

if (-not (Get-Command haxe -ErrorAction SilentlyContinue)) {
    throw "haxe not found on PATH. Set NC_HAXE_DIR or add Haxe to PATH."
}
if (-not (Test-Path $NekoDir)) {
    throw "NEKOPATH directory not found: $NekoDir (override with NC_NEKO_DIR)."
}
$env:NEKOPATH = $NekoDir

# Project-local haxelib repo: keeps pinned versions isolated from other projects.
$ProjLib = Join-Path $Root '.haxelib'
$env:HAXELIB_PATH = $ProjLib
New-Item -ItemType Directory -Path $ProjLib -Force | Out-Null

Write-Host "Haxe   : $(haxe --version)"
Write-Host "Neko   : $NekoDir"
Write-Host "haxelib: $ProjLib"

# ------------------------------------------------------------------- deps
# Versions mirror Project.xml's <haxelib version="..."/> pins.
$Pinned = [ordered]@{
    'openfl'         = '9.5.2'
    'flixel'         = '6.2.1'
    'flixel-addons'  = '4.0.2'
    'flixel-ui'      = '2.6.5'
    'lime'           = '8.3.2'
    'newgrounds'     = '2.0.3'
    'format'         = '3.8.0'
    'hxp'            = '1.3.1'
    'hxcpp'          = '4.3.2'
}

function Get-Current([string]$Lib) {
    $f = Join-Path $ProjLib "$Lib\.current"
    if (Test-Path $f) { (Get-Content $f -Raw).Trim() } else { $null }
}

foreach ($pair in $Pinned.GetEnumerator()) {
    $lib = $pair.Key; $want = $pair.Value
    $have = Get-Current $lib
    if ($have -eq $want) {
        Write-Host "  $lib $want  (already installed)"
        continue
    }
    Write-Host "  $lib $want  (installing...)"
    & haxelib install $lib $want | Select-Object -Last 2
    if ($LASTEXITCODE -ne 0) {
        # Offline fallback: reuse the machine-wide copy if it is the same version.
        $sysLib = Join-Path $HaxeLibSource $lib
        $sysVer = $want -replace '\.', ','
        if (Test-Path (Join-Path $sysLib $sysVer)) {
            Write-Warning "  download failed; linking machine-wide copy of $lib $want"
            $dst = Join-Path $ProjLib $lib
            New-Item -ItemType Directory -Path $dst -Force | Out-Null
            New-Item -ItemType Junction -Path (Join-Path $dst $sysVer) `
                -Target (Join-Path $sysLib $sysVer) | Out-Null
            Set-Content -Path (Join-Path $dst '.current') -Value $want -NoNewline
        } else {
            throw "failed to install $lib $want"
        }
    }
}

# hscript-meteoric is a git dependency (script.hx / script.lua compile target).
if (-not (Get-Current 'hscript-meteoric')) {
    Write-Host "  hscript-meteoric (git)"
    & haxelib git hscript-meteoric https://github.com/Bonus-XK/hscript-meteoric.git 2>&1 |
        Select-Object -Last 2
    if ($LASTEXITCODE -ne 0) { throw 'failed to install hscript-meteoric' }
}

if ($SetupOnly) {
    Write-Host 'Dependencies ready. Re-run without -SetupOnly to build.'
    exit 0
}

# ------------------------------------------------------------------ build
if ($Clean -or -not $Release) {
    # AGENTS.md: haxedef changes need a clean rebuild; incremental builds can
    # leave stale generated code behind.
}

$outDir = if ($Release) { 'export\release\windows' } else { 'export\debug\windows' }
if ($Clean -and (Test-Path $outDir)) {
    Write-Host "cleaning $outDir"
    # hxcpp leaves files that can be locked briefly by antivirus / a dying
    # linker process; retry instead of aborting the whole build.
    for ($i = 0; $i -lt 5; $i++) {
        try {
            Remove-Item $outDir -Recurse -Force -ErrorAction Stop
            break
        } catch {
            if ($i -eq 4) {
                Write-Warning "could not fully clean $outDir ($($_.Exception.Message)); continuing"
            } else {
                Start-Sleep -Milliseconds 700
            }
        }
    }
}

$target = if ($Release) { @('windows', '-release') } else { @('windows', '-debug') }
Write-Host "=== lime build $($target -join ' ') ==="
& haxelib run lime build @target 2>&1 |
    Where-Object { $_ -notmatch 'Warning :' } |
    Select-Object -Last 25
if ($LASTEXITCODE -ne 0) { throw "build failed (exit $LASTEXITCODE)" }

$exe = Join-Path $outDir 'bin\Funkin.exe'
if (-not (Test-Path $exe)) { throw "build reported success but $exe is missing" }

$info = Get-Item $exe
Write-Host ""
Write-Host ("Build OK: {0}  ({1:N1} MB)  {2}" -f $exe, ($info.Length / 1MB), $info.LastWriteTime)
