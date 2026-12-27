# Opens the butler session again when it is closed. No AI, no token use. Meant to run every 5 minutes.
# After 3 failures in a row it stops trying and tells you once; "keep-butler.ps1 -Reset" lets it try again.
# usage: keep-butler.ps1 [-Name butler] | -Install | -Remove | -Reset
param([string]$Name = "butler", [switch]$Install, [switch]$Remove, [switch]$Reset, [string]$Config)
$ErrorActionPreference = "Stop"
if (-not $Config) {
    $repo = Split-Path $PSScriptRoot; $Config = Join-Path $repo "mcp\sessions.json"
    $outside = Join-Path (Split-Path $repo) "mcp\sessions.json"      # an older setup keeps the folder mcp next to myMCP
    if (-not (Test-Path -LiteralPath $Config) -and (Test-Path -LiteralPath $outside)) { $Config = $outside }
}
$task = "claude-keep-$Name"; $count = Join-Path (Split-Path $Config) "$Name.failures"; $session = Join-Path (Split-Path $PSScriptRoot) "powershell\session.ps1"
if ($Install) {
    # Runs only while you are signed in to Windows, because a session needs a window.
    $a = New-ScheduledTaskAction -Execute "powershell.exe" -Argument "-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$PSCommandPath`" -Name $Name"
    $t = New-ScheduledTaskTrigger -Once -At (Get-Date) -RepetitionInterval (New-TimeSpan -Minutes 5)
    $set = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable -MultipleInstances IgnoreNew
    Register-ScheduledTask -TaskName $task -Action $a -Trigger $t -Settings $set | Out-Null; "Installed the scheduled task $task."; return
}
if ($Remove) { Unregister-ScheduledTask -TaskName $task -Confirm:$false; "Removed the scheduled task $task."; return }
if ($Reset) { Remove-Item -LiteralPath $count -ErrorAction SilentlyContinue; "Counter cleared."; return }

function Send-Note($text) {
    $bash = "C:\Program Files\Git\bin\bash.exe"; $notify = Join-Path (Split-Path $PSScriptRoot) "bash\notify-discord.sh"
    if ((Test-Path $bash) -and (Test-Path $notify)) { & $bash ($notify -replace '\\', '/') $text | Out-Null }
    $text
}
function Invoke-Session { & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $session @args -Config $Config }
if ((Invoke-Session status) -match "^${Name}: open") { Remove-Item -LiteralPath $count -ErrorAction SilentlyContinue; return }
$failed = if (Test-Path -LiteralPath $count) { [int](Get-Content -LiteralPath $count) } else { 0 }
if ($failed -ge 3) { return }
$ErrorActionPreference = "Continue"; $out = Invoke-Session start $Name; $ok = $LASTEXITCODE -eq 0
if ($ok) { Remove-Item -LiteralPath $count -ErrorAction SilentlyContinue; Send-Note "The $Name session was closed and is open again."; return }
Invoke-Session stop $Name -Force | Out-Null       # a window that receives nothing is of no use
Set-Content -LiteralPath $count -Value (++$failed)
if ($failed -eq 3) { Send-Note "The $Name session could not be opened 3 times. Last answer: $out" }
