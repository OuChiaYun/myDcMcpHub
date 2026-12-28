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
            permission = $(if ($s.permission) { $s.permission } else { "normal" }); roles = @($s.roles | Where-Object { $_ } | Select-Object -Unique)
            folder = $folder; state = $state; sessionId = $(if (Test-Path -LiteralPath $id) { "$(Get-Content -LiteralPath $id -TotalCount 1)".Trim() })
            token = "$($j.token)"; userId = "$($j.userId)"; channels = @($s.channels | Where-Object { $_ })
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
    if (@($s.permission).Count -ne 1) { $wrong += "only one permission is allowed" }
    $parts = @{ permissions = $s.permission; roles = $s.roles }
    foreach ($k in $parts.Keys) {
        $known = @(Get-ChildItem -LiteralPath (Join-Path (Split-Path $PSScriptRoot) $k) -Directory | ForEach-Object { $_.Name })
        foreach ($r in $parts[$k]) { if ($r -notin $known) { $wrong += "'$r' is not in the folder $k (known: $($known -join ', '))" } }
    }
    foreach ($c in $s.channels) { if ("$c" -notmatch '^\d{17,20}$') { $wrong += "not a channel ID: '$c'" } }
    if (-not $s.folder -or $s.folder -match '[<>|?*"]' -or -not (Test-Path -LiteralPath $s.folder -PathType Container)) { $wrong += "no such folder: '$($s.folder)'" }
    foreach ($n in $Set.All.Keys) {
        if ($n -eq $Name) { continue }
        if ($Set.All[$n].folder -eq $s.folder) { $wrong += "'$n' uses the same folder" }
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
function Write-Rules($s) {                          # the permission and the roles of the session, as options for Claude Code
    $repo = Split-Path $PSScriptRoot
    $rules = Join-Path $s.state "session-rules.md"; $settings = Join-Path $s.state "session-permissions.json"
    # what the session may do comes only from its permission; a role is only text and cannot allow anything
    $files = @("common.md", "permissions\$($s.permission)\rules.md") + @($s.roles | ForEach-Object { "roles\$_\rules.md" })
    [IO.File]::WriteAllText($rules, (($files | ForEach-Object { [IO.File]::ReadAllText((Join-Path $repo $_)) }) -join "`n"))
    # Claude Code writes C:\folder as //c/folder in a permission
    $path = "//" + $repo.Substring(0, 1).ToLower() + $repo.Substring(2).Replace('\', '/')
    [IO.File]::WriteAllText($settings, [IO.File]::ReadAllText((Join-Path $repo "permissions\$($s.permission)\settings.json")).Replace("{repo}", $path))
    # snapshot off: a continued conversation must follow the rules of today, not those of its first start
    @("--settings", $settings, "--append-system-prompt-file", $rules, "--system-prompt-snapshot", "off")
}
function Save-SessionId($s, [string]$Id) {          # to continue the same conversation later
    New-Item -ItemType Directory -Force $s.state | Out-Null
    [IO.File]::WriteAllText((Join-Path $s.state "session-id"), $Id); $s.sessionId = $Id
}
