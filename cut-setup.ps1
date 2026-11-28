param(
    [string]$Path = ".",
    [switch]$All,
    [switch]$OpenCode,
    [switch]$Claude,
    [switch]$Cursor,
    [switch]$DryRun,
    [switch]$Force
)

$ErrorActionPreference = "Stop"

if ($All -or (-not $OpenCode -and -not $Claude -and -not $Cursor)) {
    $OpenCode = $true
    $Claude = $true
    $Cursor = $true
}

$header = '<!-- managed by agentcut -->'
$body = @'
<!-- managed by agentcut -->
Investigate $ARGUMENTS:
1. Slice the failing command output or log file with `logcut` (`slice`, `test`, or `build`) to get redacted errors and surviving app frames.
2. Take the surviving symbols and each `path:line` reference from that report.
3. Call `treecut slice_symbol` on those symbols to see their definitions and callers.
4. Propose the smallest fix that makes the failing case pass, and add a test.
'@

function Save-Json {
    param([string]$ConfigPath, [object]$Config)

    $rendered = ($Config | ConvertTo-Json -Depth 20) + "`n"
    $current = ""
    if (Test-Path $ConfigPath) { $current = Get-Content -Raw $ConfigPath }
    if ($current -eq $rendered) { return }
    if ($DryRun) { Write-Host "would write $ConfigPath"; return }
    $tmp = "$ConfigPath.cut-setup.tmp"
    [System.IO.File]::WriteAllText($tmp, $rendered)
    Move-Item -Force $tmp $ConfigPath
}

function Merge-Config {
    param([string]$ConfigPath, [string]$HostKind)

    if (Test-Path $ConfigPath) {
        try { $cfg = Get-Content -Raw $ConfigPath | ConvertFrom-Json }
        catch { Write-Error "cut-setup: cannot read ${ConfigPath}: $_"; exit 2 }
    } else {
        $cfg = [pscustomobject]@{}
    }
    if ($cfg -isnot [pscustomobject]) { Write-Error "cut-setup: ${ConfigPath} must hold a JSON object"; exit 2 }

    if ($HostKind -eq "opencode") {
        if (-not $cfg.PSObject.Properties["mcp"]) {
            $cfg | Add-Member -NotePropertyName mcp -NotePropertyValue ([pscustomobject]@{})
        }
        $mcp = $cfg.mcp
        if ($mcp -isnot [pscustomobject]) { Write-Error "cut-setup: ${ConfigPath}: mcp must be an object"; exit 2 }
        if (-not $mcp.PSObject.Properties["servers"]) {
            $mcp | Add-Member -NotePropertyName servers -NotePropertyValue ([pscustomobject]@{})
        }
        $container = $mcp.servers
        $treecutValue = [pscustomobject]@{ type = "local"; command = @("treecut", "mcp") }
        $logcutValue = [pscustomobject]@{ type = "local"; command = @("logcut", "mcp") }
    } else {
        if (-not $cfg.PSObject.Properties["mcpServers"]) {
            $cfg | Add-Member -NotePropertyName mcpServers -NotePropertyValue ([pscustomobject]@{})
        }
        $container = $cfg.mcpServers
        $treecutValue = [pscustomobject]@{ command = "treecut"; args = @("mcp") }
        $logcutValue = [pscustomobject]@{ command = "logcut"; args = @("mcp") }
    }
    if ($container -isnot [pscustomobject]) { Write-Error "cut-setup: ${ConfigPath}: server container must be an object"; exit 2 }

    foreach ($entry in @(@{ Name = "treecut"; Value = $treecutValue }, @{ Name = "logcut"; Value = $logcutValue })) {
        $name = $entry.Name
        $value = $entry.Value
        $existing = $container.PSObject.Properties[$name]
        if ($null -ne $existing) {
            $actual = $existing.Value | ConvertTo-Json -Compress -Depth 20
            $wanted = $value | ConvertTo-Json -Compress -Depth 20
            if ($actual -ne $wanted) { Write-Warning "keeping existing ${ConfigPath}: $name" }
        } else {
            $container | Add-Member -NotePropertyName $name -NotePropertyValue $value
        }
    }
    Save-Json $ConfigPath $cfg
}

function Write-CommandFile {
    param([string]$CommandPath, [string]$FrontMatter)

    if (Test-Path $CommandPath) {
        $firstLines = (Get-Content $CommandPath -TotalCount 3) -join "`n"
        if ($firstLines -notlike "*$header*" -and -not $Force) {
            Write-Warning "keeping existing $CommandPath"
            return
        }
    }
    if ($DryRun) { Write-Host "would write $CommandPath"; return }
    $dir = Split-Path -Parent $CommandPath
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
    $tmp = "$CommandPath.cut-setup.tmp"
    [System.IO.File]::WriteAllText($tmp, $FrontMatter + "`n" + $body + "`n")
    Move-Item -Force $tmp $CommandPath
}

$frontMatter = @'
---
description: Debug a failure with logcut and treecut
---
'@
$cursorFrontMatter = @'
---
description: Debug a failure with logcut and treecut
alwaysApply: false
---
'@

if ($OpenCode) {
    Merge-Config (Join-Path $Path "opencode.json") "opencode"
    Write-CommandFile (Join-Path $Path ".opencode\commands\cut-debug.md") $frontMatter
}
if ($Claude) {
    Merge-Config (Join-Path $Path ".mcp.json") "claude"
    Write-CommandFile (Join-Path $Path ".claude\commands\cut-debug.md") $frontMatter
}
if ($Cursor) {
    Merge-Config (Join-Path $Path ".cursor\mcp.json") "cursor"
    Write-CommandFile (Join-Path $Path ".cursor\rules\cut-debug.mdc") $cursorFrontMatter
}
