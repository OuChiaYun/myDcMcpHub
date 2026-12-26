# Closes terminal windows in which nothing runs any more. Sessions, scripts and every window with a running program stay open.
# usage: close-terminals.ps1 -Check       only list them
#        close-terminals.ps1              close the empty ones
#        close-terminals.ps1 -Id <pid>    close one window listed as "maybe"
param([switch]$Check, [int]$Id)
$ErrorActionPreference = "Stop"
$all = @(Get-CimInstance Win32_Process)
$found = foreach ($p in $all | Where-Object { $_.Name -match '^(powershell|pwsh|cmd)\.exe$' }) {
    $parent = ($all | Where-Object ProcessId -eq $p.ParentProcessId).Name
    if ($parent -notin "WindowsTerminal.exe", "explorer.exe") { continue }                    # not opened by hand
    if ($all | Where-Object { $_.ParentProcessId -eq $p.ProcessId -and $_.Name -ne "conhost.exe" }) { continue }     # a program runs in it
    $arguments = ($p.CommandLine -replace '^\s*("[^"]*"|\S+)', '').Trim()
    if ($arguments -and $arguments -notmatch '(^|\s)[-/](NoExit|k)\b') { continue }           # a script that may only be waiting
    [pscustomobject]@{ Id = $p.ProcessId; Name = $p.Name; Since = $p.CreationDate; State = $(if ($arguments) { "maybe" } else { "empty" }) }
}
if (-not $found) { "No empty terminals."; return }
if ($Check) { $found | ForEach-Object { "{0}: {1} (process {2}, opened {3:MM-dd HH:mm})" -f $_.State, $_.Name, $_.Id, $_.Since }; return }
$close = @(if ($Id) { $found | Where-Object Id -eq $Id } else { $found | Where-Object State -eq "empty" })
if (-not $close) { "Nothing closed. Use -Check to see the list."; return }
foreach ($t in $close) { Stop-Process -Id $t.Id -Force -Confirm:$false; "Closed: $($t.Name) (process $($t.Id))" }
