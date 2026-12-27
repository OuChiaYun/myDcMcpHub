# Checks that a session which was just opened receives Discord messages, and remembers its session ID.
# It reads the connection log of Claude Code. The result goes to Discord by webhook, so it arrives also when the session is deaf.
# usage: check-session.ps1 -Name <name> -Since <UTC time> [-Seconds 180] [-Quiet]     exit 0: receives messages, 1: does not
param([Parameter(Mandatory)][string]$Name, [Parameter(Mandatory)][string]$Since, [int]$Seconds = 180, [switch]$Quiet, [string]$Config)
$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "settings.ps1"); $set = Read-Settings $Config; $Config = $set.Config; $s = $set.All[$Name]
$style = [Globalization.DateTimeStyles]::RoundtripKind; $from = [datetime]::Parse($Since, [Globalization.CultureInfo]::InvariantCulture, $style).ToUniversalTime()
$slug = $s.folder -replace '[^A-Za-z0-9]', '-'
$logs = "$env:LOCALAPPDATA\claude-cli-nodejs\Cache\$slug\mcp-logs-plugin-discord-discord"
$end = (Get-Date).AddSeconds($Seconds); $id = $null; $why = "no connection to the Discord server"
do {
    foreach ($f in Get-ChildItem -LiteralPath $logs -Filter *.jsonl -ErrorAction SilentlyContinue) {
        # the name of a log is the time of its connection: 2026-01-31T01-02-03-456Z.jsonl
        $t = [datetime]::MinValue
        if (-not [datetime]::TryParseExact($f.BaseName, "yyyy-MM-ddTHH-mm-ss-fffZ", [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]"AssumeUniversal,AdjustToUniversal", [ref]$t) -or $t -lt $from) { continue }
        $text = @(Get-Content -LiteralPath $f.FullName -TotalCount 40 -Encoding UTF8)
        if ($text -match "Channel notifications registered") { $id = ($text[0] | ConvertFrom-Json).sessionId; break }
        if ($text -match "not in --channels list") { $why = "connected, but opened without --channels" }
    }
    if ($id) { break }
    Start-Sleep -Seconds 3
} while ((Get-Date) -lt $end)
if ($id) {
    if ($s.sessionId -ne $id) { Save-SessionId $s $id }
    $msg = "Session '$Name' is open and receives messages ($($id.Substring(0, 8)))."
} else { $msg = "Session '$Name' does NOT receive messages: $why. Please look at the computer." }
$msg
if (-not $Quiet) {
    $bash = "C:\Program Files\Git\bin\bash.exe"; $notify = Join-Path (Split-Path $PSScriptRoot) "bash\notify-discord.sh"
    if ((Test-Path $bash) -and (Test-Path $notify)) { & $bash ($notify -replace '\\', '/') $msg | Out-Null }
}
if ($id) { exit 0 } else { exit 1 }
