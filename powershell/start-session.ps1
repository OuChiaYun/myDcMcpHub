# Opens the Claude Code session of one project and continues the same conversation.
# It runs in the current window. session.ps1 opens a new window for it.
# usage: start-session.ps1 -Name <name in sessions.json> [-New] [-DryRun] [-NoCheck]
#   -New     start a new conversation (needed the first time)
#   -DryRun  only show what would be started
#   -NoCheck do not check the connection afterwards
param([Parameter(Mandatory)][string]$Name, [switch]$New, [switch]$DryRun, [switch]$NoCheck, [string]$Config)
$ErrorActionPreference = "Stop"
if (-not $Config) {
    $repo = Split-Path $PSScriptRoot; $Config = Join-Path $repo "mcp\sessions.json"
    $outside = Join-Path (Split-Path $repo) "mcp\sessions.json"      # an older setup keeps the folder mcp next to myMCP
    if (-not (Test-Path -LiteralPath $Config) -and (Test-Path -LiteralPath $outside)) { $Config = $outside }
}
if (-not (Test-Path -LiteralPath $Config)) { throw "No settings: $Config (run powershell\setup.ps1 first)" }
$s = (Get-Content -LiteralPath $Config -Raw -Encoding UTF8 | ConvertFrom-Json).$Name
if (-not $s) { throw "'$Name' is not in $Config" }
if (-not (Test-Path -LiteralPath $s.folder)) { throw "No such folder: $($s.folder)" }
$state = if ([IO.Path]::IsPathRooted($s.stateDir)) { $s.stateDir } else { Join-Path (Split-Path $Config) $s.stateDir }
if (-not (Test-Path -LiteralPath (Join-Path $state ".env"))) { throw "No bot settings in $state" }

# Two sessions with the same bot answer in each other's channels: refuse the second one.
$lock = Join-Path $state "session.pid"
if (Test-Path -LiteralPath $lock) {
    $old = Get-Process -Id ([int](Get-Content -LiteralPath $lock)) -ErrorAction SilentlyContinue
    if ($old -and $old.ProcessName -match 'powershell|pwsh') { throw "A session with this bot is open already (process $($old.Id))" }
}

$run = @("--channels", "plugin:discord@claude-plugins-official")
if (-not $New) {
    # Never fall back to a new conversation silently: it would know nothing of the earlier work.
    if (-not $s.sessionId) { throw "No sessionId for '$Name'. Use -New the first time." }
    $slug = $s.folder -replace '[^A-Za-z0-9]', '-'
    if (-not (Test-Path -LiteralPath "$HOME\.claude\projects\$slug\$($s.sessionId).jsonl")) { throw "The conversation $($s.sessionId) was not found. Correct sessionId in $Config, or use -New." }
    $run = @("--resume", $s.sessionId) + $run
}
if ($DryRun) { "folder:  $($s.folder)"; "bot:     $state"; "command: claude $($run -join ' ')"; return }

Set-Content -LiteralPath $lock -Value $PID
# The project chooses the emoji for a received message (env.DISCORD_ACK_REACTION in its Claude settings). Only that field of access.json is changed.
foreach ($f in "settings.local.json", "settings.json") {
    $p = Join-Path $s.folder ".claude\$f"; if (-not (Test-Path -LiteralPath $p)) { continue }
    $e = try { (Get-Content -LiteralPath $p -Raw -Encoding UTF8 | ConvertFrom-Json).env.DISCORD_ACK_REACTION } catch { Write-Warning "$p cannot be read: $_" }
    if ($null -eq $e) { continue }
    $file = Join-Path $state "access.json"; $a = Get-Content -LiteralPath $file -Raw -Encoding UTF8 | ConvertFrom-Json
    if ($a.ackReaction -cne $e) { $a | Add-Member -NotePropertyName ackReaction -NotePropertyValue "$e" -Force; [IO.File]::WriteAllText($file, ($a | ConvertTo-Json -Depth 10)) }
    break
}
if (-not $NoCheck) {
    $check = Join-Path $PSScriptRoot "check-session.ps1"; $since = (Get-Date).ToUniversalTime().ToString("o")
    Start-Process powershell -WindowStyle Hidden -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$check`" -Name `"$Name`" -Since $since -Config `"$Config`""
}
# Opened by another session, this one would inherit its identity and its bot: keep only the user's own variables.
Get-ChildItem env: | Where-Object { $_.Name -match '^(CLAUDE|DISCORD_|AI_AGENT$)' } | ForEach-Object {
    $own = [Environment]::GetEnvironmentVariable($_.Name, "User"); if (-not $own) { $own = [Environment]::GetEnvironmentVariable($_.Name, "Machine") }
    if ($own) { Set-Item "env:$($_.Name)" $own } else { Remove-Item "env:$($_.Name)" }
}
$env:DISCORD_STATE_DIR = $state
# a new skill gets its emoji (choose a skill while typing in Discord); in the background, the session does not wait for it
if (Get-Command python -ErrorAction SilentlyContinue) { Start-Process python -WindowStyle Hidden -ArgumentList "`"$(Join-Path (Split-Path $PSScriptRoot) 'python\skill_emojis.py')`" --mcp `"$(Split-Path $Config)`"" }
# A Claude Code opened without bot settings fails to start the Discord server, and that failure is remembered for all sessions for a while. Forget it.
$failed = "$HOME\.claude\mcp-needs-auth-cache.json"
if (Test-Path -LiteralPath $failed) {
    try {
        $r = Get-Content -LiteralPath $failed -Raw -Encoding UTF8 | ConvertFrom-Json
        if ($r."plugin:discord:discord") { $r.PSObject.Properties.Remove("plugin:discord:discord"); [IO.File]::WriteAllText($failed, ($r | ConvertTo-Json -Depth 5 -Compress)) }
    } catch { Write-Warning "$failed cannot be read: $_" }
}
$host.UI.RawUI.WindowTitle = "Claude Code - Discord - $Name (do not close)"
Set-Location -LiteralPath $s.folder
try { claude @run } finally { Remove-Item -LiteralPath $lock -ErrorAction SilentlyContinue }
