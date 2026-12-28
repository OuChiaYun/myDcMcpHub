# Opens the Claude Code session of one project and continues the same conversation.
# It runs in the current window. session.ps1 opens a new window for it.
# usage: start-session.ps1 -Name <name in sessions.json> [-New] [-DryRun] [-NoCheck]
#   -New     start a new conversation (the first time it does so by itself)
#   -DryRun  only show what would be started
#   -NoCheck do not check the connection afterwards
param([Parameter(Mandatory)][string]$Name, [switch]$New, [switch]$DryRun, [switch]$NoCheck, [string]$Config)
$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "settings.ps1"); $set = Read-Settings $Config; $Config = $set.Config
$s = $set.All[$Name]
if (-not $s) { throw "'$Name' is not in $Config" }
Test-Settings $set $Name; $state = $s.state

# Two sessions with the same bot answer in each other's channels: refuse the second one.
$lock = Join-Path $state "session.pid"
if (Test-Path -LiteralPath $lock) {
    $old = Get-Process -Id ([int](Get-Content -LiteralPath $lock)) -ErrorAction SilentlyContinue
    if ($old -and $old.ProcessName -match 'powershell|pwsh') { throw "A session with this bot is open already (process $($old.Id))" }
}

$run = @("--channels", "plugin:discord@claude-plugins-official")
if (-not $New -and $s.sessionId) {
    # Never fall back to a new conversation silently: it would know nothing of the earlier work.
    $slug = $s.folder -replace '[^A-Za-z0-9]', '-'
    if (-not (Test-Path -LiteralPath "$HOME\.claude\projects\$slug\$($s.sessionId).jsonl")) { throw "The conversation $($s.sessionId) was not found. Use -New for a new one." }
    $run = @("--resume", $s.sessionId) + $run
}
if ($DryRun) { "permission: $($s.permission)"; "roles:   $($s.roles -join ', ')"; "folder:  $($s.folder)"; "bot:     $state"; "command: claude $($run -join ' ')"; return }

Write-State $s; $run += Write-Rules $s
Set-Content -LiteralPath $lock -Value $PID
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
if (Get-Command python -ErrorAction SilentlyContinue) { Start-Process python -WindowStyle Hidden -ArgumentList "`"$(Join-Path (Split-Path $PSScriptRoot) 'python\skill_emojis.py')`" --config `"$Config`"" }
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
