# Used by the other scripts: reads sessions.json, the only settings file. Each entry of "sessions" is one session.
# The Discord plugin wants a folder with .env and access.json for each session. Write-State makes it from sessions.json at every start,
# in ~/.claude/channels/myMCP/<name> (or in "dataDir" of sessions.json). Nobody has to edit it.
function Read-Settings([string]$Config) {
    $repo = Split-Path $PSScriptRoot
    if (-not $Config) { $Config = Join-Path $repo "sessions.json" }
    if (-not (Test-Path -LiteralPath $Config)) { throw "No $Config. Copy sessions.example.json to sessions.json and fill it in." }
    $Config = (Get-Item -LiteralPath $Config).FullName
    try { $j = Get-Content -LiteralPath $Config -Raw -Encoding UTF8 | ConvertFrom-Json } catch { throw "$Config is not correct JSON: $_" }
    $data = if ($j.dataDir) { "$($j.dataDir)" -replace '^~(?=[\\/]|$)', $HOME.Replace('$', '$$') } else { "$HOME\.claude\channels\myMCP" }
    New-Item -ItemType Directory -Force $data | Out-Null
    $all = [ordered]@{}
    foreach ($p in @($j.sessions.PSObject.Properties)) {
        if (-not $p) { continue }
        if ($p.Name -notmatch '^[A-Za-z0-9][A-Za-z0-9_-]*$') { throw "Use only letters, digits, - and _ in the name of a session: '$($p.Name)'" }
        $s = $p.Value; $state = Join-Path $data $p.Name; $id = Join-Path $state "session-id"
        $folder = "$($s.folder)"; if ($folder -and -not [IO.Path]::IsPathRooted($folder)) { $folder = Join-Path $repo $folder }
        if ($folder -and $folder -notmatch '[<>|?*"]') { $folder = [IO.Path]::GetFullPath($folder).TrimEnd('\') }
        $all[$p.Name] = [pscustomobject]@{
            folder = $folder; state = $state; sessionId = $(if (Test-Path -LiteralPath $id) { "$(Get-Content -LiteralPath $id -TotalCount 1)".Trim() })
            token = $(if ($s.token) { "$($s.token)" } else { "$($j.token)" }); userId = "$($j.userId)"; channels = @($s.channels | Where-Object { $_ })
            ackReaction = $(if ($null -ne $s.ackReaction) { "$($s.ackReaction)" } else { [char]::ConvertFromUtf32(0x1F440) })
            requireMention = $(if ($null -ne $s.requireMention) { [bool]$s.requireMention } else { $true })
        }
    }
    if (-not $all.Count) { throw "No session in $Config" }
    [pscustomobject]@{ Config = $Config; Data = $data; All = $all }
}
function Test-Settings($Set, [string]$Name) {       # what is wrong with this session, before anything is opened
    $s = $Set.All[$Name]; $wrong = @()
    if (-not $s.token -or $s.token -match '[<>\s]') { $wrong += "token is not filled in" }
    if ($s.userId -notmatch '^\d{17,20}$') { $wrong += "userId is not a Discord ID: '$($s.userId)'" }
    if (-not $s.channels) { $wrong += "no channels" }
    foreach ($c in $s.channels) { if ("$c" -notmatch '^\d{17,20}$') { $wrong += "not a channel ID: '$c'" } }
    if (-not $s.folder -or $s.folder -match '[<>|?*"]' -or -not (Test-Path -LiteralPath $s.folder -PathType Container)) { $wrong += "no such folder: '$($s.folder)'" }
    foreach ($n in $Set.All.Keys) {
        if ($n -eq $Name) { continue }
        if ($Set.All[$n].folder -eq $s.folder) { $wrong += "'$n' uses the same folder" }
        if ($Set.All[$n].token -cne $s.token) { continue }
        foreach ($c in $s.channels) { if ($c -in $Set.All[$n].channels) { $wrong += "'$n' uses the same channel: $c" } }
    }
    if ($wrong) { throw "Correct '$Name' in $($Set.Config): $($wrong -join '; ')" }
}
function Write-State($s) {
    New-Item -ItemType Directory -Force $s.state | Out-Null
    $groups = [ordered]@{}; foreach ($c in $s.channels) { $groups["$c"] = [ordered]@{ requireMention = $s.requireMention; allowFrom = @($s.userId) } }
    $access = [ordered]@{ dmPolicy = "allowlist"; ackReaction = $s.ackReaction; allowFrom = @($s.userId); groups = $groups; pending = @{} }
    [IO.File]::WriteAllText((Join-Path $s.state ".env"), "DISCORD_BOT_TOKEN=$($s.token)`n")
    [IO.File]::WriteAllText((Join-Path $s.state "access.json"), ($access | ConvertTo-Json -Depth 5))
}
function Save-SessionId($s, [string]$Id) {          # to continue the same conversation later
    New-Item -ItemType Directory -Force $s.state | Out-Null
    [IO.File]::WriteAllText((Join-Path $s.state "session-id"), $Id); $s.sessionId = $Id
}
