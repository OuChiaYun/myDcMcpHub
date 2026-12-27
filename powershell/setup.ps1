# Creates the folder mcp next to myMCP and the settings of one session. Nothing that exists is overwritten.
# usage: setup.ps1                                       first time: creates mcp and the butler
#        setup.ps1 -Name my-project -Folder C:\path      adds a session for a project
#        optional: -User <Discord user id> -Channel <channel id>       what is missing is asked for
param([string]$Name = "butler", [string]$Folder, [string]$User, [string]$Channel, [string]$Mcp)
$ErrorActionPreference = "Stop"
$repo = Split-Path $PSScriptRoot
if (-not $Mcp) { $Mcp = Join-Path (Split-Path $repo) "mcp" }
$config = Join-Path $Mcp "sessions.json"; $state = Join-Path $Mcp $Name
if ($Name -notmatch '^[A-Za-z0-9][A-Za-z0-9_-]*$') { throw "Use only letters, digits, - and _ in the name: $Name" }
$all = if (Test-Path -LiteralPath $config) { Get-Content -LiteralPath $config -Raw -Encoding UTF8 | ConvertFrom-Json } else { New-Object psobject }
$names = @($all.PSObject.Properties | ForEach-Object { $_.Name })
if ($Name -in $names) { "'$Name' is set up already: $config"; return }
if (Test-Path -LiteralPath $state) { throw "$state exists already, but '$Name' is not in $config. Nothing was changed." }

foreach ($t in "claude", "bun", "python") { if (-not (Get-Command $t -ErrorAction SilentlyContinue)) { Write-Warning "$t was not found. Install it before you start a session." } }

if (-not $Folder) { $Folder = if ($Name -eq "butler") { Join-Path $repo "butler" } else { Read-Host "Project folder of $Name" } }
if (-not (Test-Path -LiteralPath $Folder -PathType Container)) { throw "No such folder: $Folder" }
$Folder = (Get-Item -LiteralPath $Folder).FullName.TrimEnd('\')
foreach ($n in $names) { if ($all.$n.folder -eq $Folder) { throw "The session '$n' uses this folder already: $Folder" } }
if (-not $User) { $User = Read-Host "Your Discord user ID" }
if (-not $Channel) { $Channel = Read-Host "Discord channel ID for $Name" }
foreach ($id in $User, $Channel) { if ($id -notmatch '^\d{17,20}$') { throw "Not a Discord ID: '$id' (turn on Developer Mode in Discord, then right-click > Copy ID)" } }

# Sessions may share one bot: an empty answer uses the bot of the first session.
$first = $null
if ($names) {
    $dir = $all.($names[0]).stateDir; if (-not [IO.Path]::IsPathRooted($dir)) { $dir = Join-Path $Mcp $dir }
    if (Test-Path -LiteralPath (Join-Path $dir ".env")) { $first = Join-Path $dir ".env" }
}
$token = $env:DISCORD_BOT_TOKEN
if (-not $token) {
    $hint = if ($first) { " (Enter: same bot as $($names[0]))" }
    $token = (New-Object Net.NetworkCredential("", (Read-Host "Bot token$hint" -AsSecureString))).Password.Trim()
}
if (-not $token -and -not $first) { throw "A bot token is needed. Nothing was changed." }

$access = Get-Content -LiteralPath (Join-Path $repo "config\access.example.json") -Raw -Encoding UTF8 | ConvertFrom-Json
$access.allowFrom = @($User)
$access.groups = [pscustomobject]@{ $Channel = [pscustomobject]@{ requireMention = $true; allowFrom = @($User) } }

New-Item -ItemType Directory -Force $state | Out-Null
if ($token) { [IO.File]::WriteAllText((Join-Path $state ".env"), "DISCORD_BOT_TOKEN=$token`n") } else { Copy-Item -LiteralPath $first (Join-Path $state ".env") }
[IO.File]::WriteAllText((Join-Path $state "access.json"), ($access | ConvertTo-Json -Depth 10))
$all | Add-Member -NotePropertyName $Name -NotePropertyValue ([pscustomobject]@{ folder = $Folder; stateDir = $Name; sessionId = "" })
[IO.File]::WriteAllText($config, ($all | ConvertTo-Json -Depth 5))
"Created: $state"
"Next: .\powershell\session.ps1 start $Name"
