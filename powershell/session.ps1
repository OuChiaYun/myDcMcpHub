# Opens, closes and lists the sessions of sessions.json.
# usage: session.ps1 status
#        session.ps1 start|stop|restart <name> [-Force]     -Force: also close a session that is working
#        session.ps1 move <name> [-Force]                   moves its bot settings to mcp\<name> and opens it again
param([Parameter(Mandatory)][ValidateSet("status", "start", "stop", "restart", "move")][string]$Action, [string]$Name, [switch]$Force, [string]$Config, [string]$Running = "$HOME\.claude\sessions")
$ErrorActionPreference = "Stop"
if (-not $Config) {
    $repo = Split-Path $PSScriptRoot; $Config = Join-Path $repo "mcp\sessions.json"
    $outside = Join-Path (Split-Path $repo) "mcp\sessions.json"      # an older setup keeps the folder mcp next to myMCP
    if (-not (Test-Path -LiteralPath $Config) -and (Test-Path -LiteralPath $outside)) { $Config = $outside }
}
if (-not (Test-Path -LiteralPath $Config)) { throw "No settings: $Config (run powershell\setup.ps1 first)" }
$all = Get-Content -LiteralPath $Config -Raw -Encoding UTF8 | ConvertFrom-Json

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
    $o = Find-Session $all.$n
    if (-not $o) { "$n is not open."; return }
    if ($o.Status -ne "idle" -and -not $Force) { throw "$n is working ($($o.Status)). Ask the user, then use -Force." }
    $all.$n.sessionId = $o.Session; [IO.File]::WriteAllText($Config, ($all | ConvertTo-Json -Depth 5))    # to continue it later
    Stop-Process -Id $o.Id -Force -Confirm:$false
    for ($i = 0; $i -lt 20 -and (Get-Process -Id $o.Id -ErrorAction SilentlyContinue); $i++) { Start-Sleep -Milliseconds 500 }
    if (Get-Process -Id $o.Id -ErrorAction SilentlyContinue) { throw "$n did not close (process $($o.Id))" }
    "$n is closed."
}
function Open-Session($n) {
    $o = Find-Session $all.$n
    if ($o) { "$n is open already (process $($o.Id), $($o.Status))."; return }
    $start = Join-Path $PSScriptRoot "start-session.ps1"; $new = if ($all.$n.sessionId) { @{} } else { @{ New = $true } }
    & $start -Name $n -Config $Config -DryRun @new | Out-Null       # wrong settings stop here, before a window opens
    $since = (Get-Date).ToUniversalTime().ToString("o")
    Start-Process powershell -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$start`" -Name `"$n`" -Config `"$Config`" -NoCheck $(if ($new.New) { '-New' })"
    & (Join-Path $PSScriptRoot "check-session.ps1") -Name $n -Since $since -Config $Config -Quiet
    if ($LASTEXITCODE) { exit 1 }
}
function Move-Settings($n) {
    $root = Split-Path $Config; $new = Join-Path $root $n; $dir = $all.$n.stateDir
    $old = if ([IO.Path]::IsPathRooted($dir)) { $dir } else { Join-Path $root $dir }
    if ($old.TrimEnd('\') -eq $new) { "The settings of $n are in $new already."; return }
    if (-not (Test-Path -LiteralPath (Join-Path $old ".env"))) { throw "No bot settings in $old" }
    if (Test-Path -LiteralPath $new) { throw "$new exists already. Nothing was changed." }
    Close-Session $n
    # the Discord server of the closed session may need a moment to end
    for ($i = 0; $i -lt 20; $i++) { try { [IO.Directory]::Move($old, $new); break } catch { $why = $_.Exception.Message; Start-Sleep -Milliseconds 500 } }
    if (Test-Path -LiteralPath $new) {
        $all.$n.stateDir = $n; [IO.File]::WriteAllText($Config, ($all | ConvertTo-Json -Depth 5))
        "The settings of $n are now in $new."
    } else { "The settings of $n could NOT be moved: $why They stay in $old." }
    Open-Session $n
}
if ($Action -eq "status") {
    foreach ($n in $all.PSObject.Properties.Name) { $o = Find-Session $all.$n; if ($o) { "{0}: open, {1}, version {3} (process {2})" -f $n, $o.Status, $o.Id, $o.Version } else { "${n}: closed" } }
    return
}
if (-not $Name -or $Name -notin $all.PSObject.Properties.Name) { throw "Unknown session '$Name'. Known: $($all.PSObject.Properties.Name -join ', ')" }
if ($Action -in "stop", "restart") { Close-Session $Name }
if ($Action -in "start", "restart") { Open-Session $Name }
if ($Action -eq "move") { Move-Settings $Name }
