# Updates Claude Code and restarts the open sessions, so that all of them use the new version. No AI, no token use.
# It runs on its own, outside every session, because a session cannot restart itself. The butler comes last.
# A session that is working is not interrupted: it is restarted when it is finished, or left alone after -WaitMinutes.
# usage: update-sessions.ps1 [-Check] [-WaitMinutes 60]     -Check: only show which sessions are old
#        update-sessions.ps1 -Restart                      no update: only restart every open session, for example after a change of the plugin
param([switch]$Check, [switch]$Restart, [int]$WaitMinutes = 60, [string]$Last = "butler", [switch]$Here, [string]$Config, [int]$Every = 15)
$ErrorActionPreference = "Stop"
if (-not $Config) {
    $repo = Split-Path $PSScriptRoot; $Config = Join-Path $repo "mcp\sessions.json"
    $outside = Join-Path (Split-Path $repo) "mcp\sessions.json"      # an older setup keeps the folder mcp next to myMCP
    if (-not (Test-Path -LiteralPath $Config) -and (Test-Path -LiteralPath $outside)) { $Config = $outside }
}
$log = Join-Path (Split-Path $Config) "update.log"; $session = Join-Path $PSScriptRoot "session.ps1"
function Write-Line($text) { $text; Add-Content -LiteralPath $log -Value "$(Get-Date -Format 'MM-dd HH:mm:ss') $text" -Encoding UTF8 }
function Send-Note($text) {
    Write-Line $text
    $bash = "C:\Program Files\Git\bin\bash.exe"; $notify = Join-Path (Split-Path $PSScriptRoot) "bash\notify-discord.sh"
    if ((Test-Path $bash) -and (Test-Path $notify)) { & $bash ($notify -replace '\\', '/') $text | Out-Null }
}
function Invoke-Session { & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $session @args -Config $Config }
function Get-Version { if ("$(& cmd.exe /c 'claude --version 2>&1')" -match '\d+\.\d+\.\d+') { $Matches[0] } else { throw "claude --version gave no version" } }
function Get-Old($version) {
    foreach ($line in Invoke-Session status) {
        if ($line -match '^(?<n>.+?): open, (?<s>.+), version (?<v>\S*) \(process' -and $Matches.v -ne $version) { [pscustomobject]@{ Name = $Matches.n; State = $Matches.s; Version = $Matches.v } }
    }
}
if ($Check) { $v = Get-Version; "Installed: $v"; Get-Old $v | ForEach-Object { "$($_.Name): $($_.Version), $($_.State)" }; return }
if (-not $Here) {
    # started through Windows itself: it goes on when the session that asked for it is closed
    $r = Invoke-CimMethod Win32_Process -MethodName Create -Arguments @{ CommandLine = "powershell.exe -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$PSCommandPath`" -Here $(if ($Restart) { '-Restart ' })-WaitMinutes $WaitMinutes -Last `"$Last`" -Config `"$Config`"" }
    if ($r.ReturnValue) { throw "The update could not be started ($($r.ReturnValue))" }
    "The $(if ($Restart) { 'restart' } else { 'update' }) has started. The result comes as a notification."; return
}
$one = New-Object Threading.Mutex($false, "claude-update-sessions")
if (-not $one.WaitOne(0)) { Write-Line "An update is running already."; return }
try {
    if ($Restart) { $version = "" }       # no session has this version, so all of them are restarted once
    else {
        $before = Get-Version; $ErrorActionPreference = "Continue"
        $out = & cmd.exe /c "claude update 2>&1"; $failed = $LASTEXITCODE; $ErrorActionPreference = "Stop"
        Write-Line "claude update: $($out -join ' ')"
        if ($failed) { Send-Note "Claude Code was not updated and no session was restarted: $($out | Select-Object -Last 1)"; return }
        $version = Get-Version
    }
    $done = @(); $bad = @(); $end = (Get-Date).AddMinutes($WaitMinutes)
    while ($true) {
        $old = @(Get-Old $version | Where-Object { $_.Name -notin ($bad + $done) }); $others = @($old | Where-Object { $_.Name -ne $Last })
        $late = (Get-Date) -ge $end
        # the butler waits for the others, but not longer than the time limit
        $now = @(if ($others -and -not $late) { $others } else { $old }) | Where-Object { $_.State -eq "idle" } | Sort-Object { $_.Name -eq $Last }
        foreach ($s in $now) {
            $ErrorActionPreference = "Continue"; $answer = Invoke-Session restart $s.Name; $ok = $LASTEXITCODE -eq 0; $ErrorActionPreference = "Stop"
            Write-Line "$($s.Name): $($answer -join ' ')"
            if ($ok) { $done += $s.Name } else { $bad += $s.Name }
        }
        $old = @(Get-Old $version | Where-Object { $_.Name -notin ($bad + $done) })
        if (-not $old -or $late) { break }
        if (-not $now) { Start-Sleep -Seconds $Every }
    }
    $text = if ($Restart) { "Restart of the open sessions" } else { "Claude Code: $before -> $version" }
    if ($done) { $text += "`nRestarted: $($done -join ', ')" }
    if ($bad) { $text += "`nNOT open again, please look at the computer: $($bad -join ', ')" }
    if ($old) { $text += "`nNot restarted, because they are working: $($old.Name -join ', ')" }
    if (-not ($done + $bad + $old.Name | Where-Object { $_ })) { $text += "`n$(if ($Restart) { 'No session is open.' } else { 'Every open session has this version already.' })" }
    Send-Note $text
} catch { Send-Note "The update stopped: $_" } finally { $one.ReleaseMutex() }
