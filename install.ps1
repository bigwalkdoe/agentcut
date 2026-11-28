param(
    [string]$BinDir = (Join-Path $env:LOCALAPPDATA "agentcut\bin")
)

$ErrorActionPreference = "Stop"

$TreecutVersion = "v0.4.4"
$LogcutVersion = "v0.3.0"

if ($env:PROCESSOR_ARCHITECTURE -ne "AMD64") {
    throw "agentcut: unsupported Windows architecture $env:PROCESSOR_ARCHITECTURE (only x64 releases exist)"
}
$suffix = "x86_64-pc-windows-msvc"

function Install-Tool {
    param([string]$Repo, [string]$Version, [string]$Binary)

    $asset = "$Binary-$suffix.zip"
    $base = "https://github.com/bigwalkdoe/$Repo/releases/download/$Version"
    $work = Join-Path ([System.IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString())
    New-Item -ItemType Directory -Path $work | Out-Null
    try {
        $archive = Join-Path $work $asset
        Invoke-WebRequest -UseBasicParsing -Uri "$base/$asset" -OutFile $archive
        $sidecar = (Invoke-WebRequest -UseBasicParsing -Uri "$base/$asset.sha256").Content
        $expected = ($sidecar -split '\s+')[0].Trim().ToLowerInvariant()
        $actual = (Get-FileHash -Algorithm SHA256 -Path $archive).Hash.ToLowerInvariant()
        if ($actual -ne $expected) { throw "agentcut: checksum mismatch for $asset" }

        Expand-Archive -Path $archive -DestinationPath $work
        $exe = Get-ChildItem -Path $work -Filter "$Binary.exe" -Recurse | Select-Object -First 1
        if (-not $exe) { throw "agentcut: $asset did not contain $Binary.exe" }
        if (-not (Test-Path $BinDir)) { New-Item -ItemType Directory -Force -Path $BinDir | Out-Null }
        Copy-Item -Force $exe.FullName (Join-Path $BinDir "$Binary.exe")
        Write-Host "agentcut: installed $(Join-Path $BinDir "$Binary.exe")"
    } finally {
        Remove-Item -Recurse -Force $work -ErrorAction SilentlyContinue
    }
}

Install-Tool -Repo "treecut" -Version $TreecutVersion -Binary "treecut"
Install-Tool -Repo "logcut" -Version $LogcutVersion -Binary "logcut"

if (-not (Test-Path $BinDir)) { New-Item -ItemType Directory -Force -Path $BinDir | Out-Null }
Copy-Item -Force (Join-Path $PSScriptRoot "cut-setup.ps1") (Join-Path $BinDir "cut-setup.ps1")
Write-Host "agentcut: installed $(Join-Path $BinDir "cut-setup.ps1")"
