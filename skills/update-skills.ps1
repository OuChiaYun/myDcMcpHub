# Installs or updates the skills of one git repository for every session on this computer (~/.claude/skills).
# Open sessions see the change without a restart.
# usage: update-skills.ps1 -Repo <git URL>    first time
#        update-skills.ps1 [-Check]           later; -Check only shows what would change
param([string]$Repo, [switch]$Check, [string]$Target = "$HOME\.claude\skills", [string]$Source = "$HOME\.claude\skills-source")
$ErrorActionPreference = "Stop"
function Invoke-Git { $old = $ErrorActionPreference; $ErrorActionPreference = "Continue"; $out = & git.exe @args 2>&1 | ForEach-Object { "$_" }; $ErrorActionPreference = $old
    if ($LASTEXITCODE) { throw "git $($args -join ' ') failed: $($out -join ' ')" }; $out }
$record = Join-Path $Source ".git\installed-skills.json"      # what this script installed: other skills are never touched
if (-not (Test-Path -LiteralPath $Source)) {
    if (-not $Repo) { throw "First time: give the repository with -Repo" }
    Invoke-Git clone --quiet $Repo $Source | Out-Null
}
$done = @{ commit = ""; skills = @() }
if (Test-Path -LiteralPath $record) { $r = Get-Content -LiteralPath $record -Raw | ConvertFrom-Json; $done = @{ commit = $r.commit; skills = @($r.skills) } }
Invoke-Git -C $Source fetch --quiet | Out-Null
$new = Invoke-Git -C $Source rev-parse "@{u}"
if ($done.commit -eq $new) { "Skills are up to date ($($new.Substring(0, 7)))."; return }
if ($done.commit) { "Changes:"; Invoke-Git -C $Source log --format="  %h %s" "$($done.commit)..$new"; Invoke-Git -C $Source diff --stat $done.commit $new -- skills }
if ($Check) { "Nothing was installed (-Check). New version: $($new.Substring(0, 7))"; return }
Invoke-Git -C $Source merge --quiet --ff-only $new | Out-Null

$names = @(Get-ChildItem -LiteralPath (Join-Path $Source "skills") -Directory | Where-Object { Test-Path -LiteralPath (Join-Path $_.FullName "SKILL.md") } | ForEach-Object Name)
foreach ($n in $names) { if ($n -notin $done.skills -and (Test-Path -LiteralPath (Join-Path $Target $n))) { throw "$Target\$n exists and was not installed by this script. Nothing was changed." } }
New-Item -ItemType Directory -Force $Target | Out-Null
foreach ($n in @($names) + @($done.skills | Where-Object { $_ -notin $names })) {
    $to = Join-Path $Target $n
    if (Test-Path -LiteralPath $to) { Remove-Item -LiteralPath $to -Recurse -Force -Confirm:$false }
    if ($n -in $names) { Copy-Item -LiteralPath (Join-Path $Source "skills\$n") -Destination $to -Recurse }
}
[IO.File]::WriteAllText($record, (@{ commit = "$new"; skills = $names } | ConvertTo-Json))
"Installed $($new.Substring(0, 7)): $($names -join ', ')"
$gone = @($done.skills | Where-Object { $_ -notin $names }); if ($gone) { "Removed: $($gone -join ', ')" }
