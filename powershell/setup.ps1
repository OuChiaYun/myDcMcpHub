# Creates the settings of every session in the folder mcp from the file .env (see .env.example). It asks nothing.
# usage: setup.ps1        run it again after a change of .env: new sessions are added, a new token is passed on.
#                         Channels, conversations and other settings that exist already are not changed.
param([string]$EnvFile, [string]$Mcp)
$ErrorActionPreference = "Stop"
$repo = Split-Path $PSScriptRoot
if (-not $EnvFile) { $EnvFile = Join-Path $repo ".env" }
if (-not $Mcp) {
    $Mcp = Join-Path $repo "mcp"; $outside = Join-Path (Split-Path $repo) "mcp"      # an older setup keeps the folder mcp next to myMCP
    if (-not (Test-Path -LiteralPath "$Mcp\sessions.json") -and (Test-Path -LiteralPath "$outside\sessions.json")) { $Mcp = $outside }
}
if (-not (Test-Path -LiteralPath $EnvFile)) { throw "No $EnvFile. Copy .env.example to .env and fill it in." }

# 1. Read and check everything first, so that a mistake leaves nothing half done.
$token = ""; $user = ""; $wanted = [ordered]@{}; $wrong = @()
foreach ($line in Get-Content -LiteralPath $EnvFile -Encoding UTF8) {
    if ($line -notmatch '^\s*([^#=\s]+)\s*=\s*(.*?)\s*$') { continue }
    $key = $Matches[1]; $value = $Matches[2].Trim('"')
    if ($key -eq "DISCORD_BOT_TOKEN") { $token = $value }
    elseif ($key -eq "DISCORD_USER_ID") { $user = $value }
    elseif ($key -match '^SESSION_([A-Za-z0-9][A-Za-z0-9_-]*)$') {
        $name = $Matches[1]; $channel, $folder = $value -split ';', 2 | ForEach-Object { $_.Trim().Trim('"') }
        if (-not $folder -and $name -eq "butler") { $folder = Join-Path $repo "butler" }
        if ($wanted.Contains($name)) { $wrong += "${key}: written twice" }
        if ($channel -notmatch '^\d{17,20}$') { $wrong += "${key}: '$channel' is not a channel ID" }
        if (-not $folder -or -not (Test-Path -LiteralPath $folder -PathType Container)) { $wrong += "${key}: no such folder: '$folder'" }
        else { $folder = (Get-Item -LiteralPath $folder).FullName.TrimEnd('\') }
        $wanted[$name] = @{ channel = $channel; folder = $folder }
    } else { $wrong += "${key}: unknown setting" }
}
if (-not $token) { $wrong += "DISCORD_BOT_TOKEN: empty" }
if ($user -notmatch '^\d{17,20}$') { $wrong += "DISCORD_USER_ID: '$user' is not a user ID" }
if (-not $wanted.Count) { $wrong += "no SESSION_<name> line" }

$config = Join-Path $Mcp "sessions.json"
$all = if (Test-Path -LiteralPath $config) { Get-Content -LiteralPath $config -Raw -Encoding UTF8 | ConvertFrom-Json } else { New-Object psobject }
$known = @($all.PSObject.Properties | ForEach-Object { $_.Name })
$used = @{}
foreach ($n in $known) { $used[$all.$n.folder] = $n }
foreach ($n in $wanted.Keys) {
    if ($n -in $known) { continue }
    $f = $wanted[$n].folder
    if ($f -and $used[$f]) { $wrong += "SESSION_${n}: the session '$($used[$f])' uses this folder already" } elseif ($f) { $used[$f] = $n }
    if (Test-Path -LiteralPath (Join-Path $Mcp $n)) { $wrong += "SESSION_${n}: $(Join-Path $Mcp $n) exists, but is not in sessions.json" }
}
if ($wrong) { throw "Nothing was changed. Correct ${EnvFile}:`n  $($wrong -join "`n  ")" }
foreach ($t in "claude", "bun", "python") { if (-not (Get-Command $t -ErrorAction SilentlyContinue)) { Write-Warning "$t was not found. Install it before you start a session." } }

# 2. Write. The first line marks a token that came from here; a session with its own bot does not have it and keeps its token.
$mark = "# written by setup.ps1 from myMCP/.env"; $text = "$mark`nDISCORD_BOT_TOKEN=$token`n"
foreach ($n in $wanted.Keys) {
    $state = Join-Path $Mcp $n; $file = Join-Path $state ".env"
    if ($n -in $known) {
        $dir = $all.$n.stateDir; if (-not [IO.Path]::IsPathRooted($dir)) { $dir = Join-Path $Mcp $dir }
        $file = Join-Path $dir ".env"; $old = if (Test-Path -LiteralPath $file) { [IO.File]::ReadAllText($file) } else { $mark }
        if ($old.StartsWith($mark) -and $old -cne $text) { [IO.File]::WriteAllText($file, $text); "${n}: new token, restart it to use it" } else { "${n}: exists already, not changed" }
        continue
    }
    $access = Get-Content -LiteralPath (Join-Path $repo "mcp\access.example.json") -Raw -Encoding UTF8 | ConvertFrom-Json
    $access.allowFrom = @($user)
    $access.groups = [pscustomobject]@{ $wanted[$n].channel = [pscustomobject]@{ requireMention = $true; allowFrom = @($user) } }
    New-Item -ItemType Directory -Force $state | Out-Null
    [IO.File]::WriteAllText($file, $text)
    [IO.File]::WriteAllText((Join-Path $state "access.json"), ($access | ConvertTo-Json -Depth 10))
    $all | Add-Member -NotePropertyName $n -NotePropertyValue ([pscustomobject]@{ folder = $wanted[$n].folder; stateDir = $n; sessionId = "" })
    [IO.File]::WriteAllText($config, ($all | ConvertTo-Json -Depth 5))
    "${n}: created in $state"
}
"Next: .\powershell\session.ps1 start <name>"
