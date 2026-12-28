# Opens, closes and lists the sessions of sessions.json.
# usage: session.ps1 status
#        session.ps1 start|stop|restart <name> [-Force]     -Force: also close a session that is working
#        session.ps1 start                                  opens every session of sessions.json that is closed
param([Parameter(Mandatory)][ValidateSet("status", "start", "stop", "restart")][string]$Action, [string]$Name, [switch]$Force, [string]$Config, [string]$Running = "$HOME\.claude\sessions")
$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "settings.ps1"); $set = Read-Settings $Config; $Config = $set.Config; $all = $set.All

# Claude Code keeps one file per open session: process, conversation, folder, busy or idle.
function Find-Session($s) {
    foreach ($f in Get-ChildItem -LiteralPath $Running -Filter *.json -ErrorAction SilentlyContinue) {
        $r = Get-Content -LiteralPath $f.FullName -Raw -Encoding UTF8 | ConvertFrom-Json
        if ($r.kind -ne "interactive" -or $r.cwd -ne $s.folder) { continue }
        $p = Get-CimInstance Win32_Process -Filter "ProcessId=$([int]$r.pid)"
        # only sessions that listen to Discord; another window in the same folder is left alone
        if ($p -and $p.Name -eq "claude.exe" -and $p.CommandLine -match "--channels") {
            $state = $r.status
            # idle, but a command it started still runs in the background: closing the session would stop that too
            if ($state -eq "idle" -and (Get-CimInstance Win32_Process -Filter "ParentProcessId=$($p.ProcessId)" | Where-Object { $_.Name -match '^(bash|powershell|pwsh)\.exe$' })) { $state = "background work" }
            return [pscustomobject]@{ Id = $p.ProcessId; Parent = $p.ParentProcessId; Status = $state; Session = $r.sessionId; Version = $r.version }
        }
    }
}
function Close-Session($n) {
    $o = Find-Session $all[$n]
    if (-not $o) { "$n is not open."; return }
    if ($o.Status -ne "idle" -and -not $Force) { throw "$n is working ($($o.Status)). Ask the user, then use -Force." }
    Save-SessionId $all[$n] $o.Session
    Stop-Process -Id $o.Id -Force -Confirm:$false
    for ($i = 0; $i -lt 20 -and (Get-Process -Id $o.Id -ErrorAction SilentlyContinue); $i++) { Start-Sleep -Milliseconds 500 }
    if (Get-Process -Id $o.Id -ErrorAction SilentlyContinue) { throw "$n did not close (process $($o.Id))" }
    "$n is closed."
}
function Open-Session($n) {
    $o = Find-Session $all[$n]
    if ($o) { "$n is open already (process $($o.Id), $($o.Status))."; return }
    $start = Join-Path $PSScriptRoot "start-session.ps1"
    & $start -Name $n -Config $Config -DryRun | Out-Null       # wrong settings stop here, before a window opens
    $since = (Get-Date).ToUniversalTime().ToString("o")
    Start-Process powershell -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$start`" -Name `"$n`" -Config `"$Config`" -NoCheck"
    & (Join-Path $PSScriptRoot "check-session.ps1") -Name $n -Since $since -Config $Config -Quiet
    if ($LASTEXITCODE) { $script:failed = $true }
}
if ($Action -eq "status") {
    foreach ($n in $all.Keys) { $o = Find-Session $all[$n]; $r = "permission: $($all[$n].permission), roles: $($all[$n].roles -join ', ')"; if ($o) { "{0}: open, {1}, version {3} (process {2}), {4}" -f $n, $o.Status, $o.Id, $o.Version, $r } else { "${n}: closed, $r" } }
    return
}
if ($Action -eq "start" -and -not $Name) {
    foreach ($n in $all.Keys) { try { Open-Session $n } catch { "${n}: $_"; $failed = $true } }
    exit [int][bool]$failed
}
if (-not $Name -or $Name -notin $all.Keys) { throw "Unknown session '$Name'. Known: $($all.Keys -join ', ')" }
if ($Action -in "stop", "restart") { Close-Session $Name }
if ($Action -in "start", "restart") { Open-Session $Name }
if ($failed) { exit 1 }
