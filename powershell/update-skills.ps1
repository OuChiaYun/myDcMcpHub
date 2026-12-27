# Installs or updates the skills of one git repository for every session on this computer.
# There is only one copy of the files: ~/.claude/skills gets a link to each skill folder in the repository.
# Open sessions see the change without a restart.
# usage: update-skills.ps1 -Repo <git URL or folder>    first time; a URL is cloned next to myDcMcpHub
#        update-skills.ps1 [-Check]                     later; -Check only shows what would change
param([string]$Repo, [switch]$Check, [string]$Target = "$HOME\.claude\skills")
$ErrorActionPreference = "Stop"
function Invoke-Git { $old = $ErrorActionPreference; $ErrorActionPreference = "Continue"; $out = & git.exe @args 2>&1 | ForEach-Object { "$_" }; $ErrorActionPreference = $old
    if ($LASTEXITCODE) { throw "git $($args -join ' ') failed: $($out -join ' ')" }; $out }
function Get-Links { @(Get-ChildItem -LiteralPath $Target -Directory -ErrorAction SilentlyContinue | Where-Object { $_.LinkType -eq "Junction" }) }

if ($Repo -and (Test-Path -LiteralPath $Repo)) { $source = (Resolve-Path -LiteralPath $Repo).Path.TrimEnd("\") }
elseif ($Repo) {
    $source = Join-Path (Split-Path (Split-Path $PSScriptRoot)) (($Repo -split "[/:]")[-1] -replace "\.git$", "")
    if (-not (Test-Path -LiteralPath $source)) { Invoke-Git clone --quiet $Repo $source | Out-Null }
}
else {
    $first = Get-Links | Where-Object { Test-Path -LiteralPath (Join-Path (Split-Path (Split-Path @($_.Target)[0])) ".git") } | Select-Object -First 1
    if (-not $first) { throw "First time: give the repository with -Repo" }
    $source = Split-Path (Split-Path @($first.Target)[0])
}
$folder = Join-Path $source "skills"

Invoke-Git -C $source fetch --quiet | Out-Null
$news = @(Invoke-Git -C $source log --format="  %h %s" "HEAD..@{u}")
if ($news) { "New on the server:"; $news; Invoke-Git -C $source diff --stat "HEAD...@{u}" -- skills } else { "Nothing new on the server." }
if (@(Invoke-Git -C $source status --porcelain)) { "There are local changes that are not committed. They are in use already." }
if ($Check) { return }
if ($news) { Invoke-Git -C $source merge --quiet --ff-only "@{u}" | Out-Null }

$names = @(Get-ChildItem -LiteralPath $folder -Directory | Where-Object { Test-Path -LiteralPath (Join-Path $_.FullName "SKILL.md") } | ForEach-Object Name)
$mine = @(Get-Links | Where-Object { (Split-Path @($_.Target)[0]) -eq $folder })
foreach ($n in $names) { if ($n -notin $mine.Name -and (Test-Path -LiteralPath (Join-Path $Target $n))) { throw "$Target\$n exists and is not a link to this repository. No link was changed." } }
New-Item -ItemType Directory -Force $Target | Out-Null
foreach ($n in $names) { if ($n -notin $mine.Name) { New-Item -ItemType Junction -Path (Join-Path $Target $n) -Target (Join-Path $folder $n) | Out-Null } }
foreach ($l in $mine) { if ($l.Name -notin $names) { [IO.Directory]::Delete($l.FullName, $false); "Removed the link: $($l.Name)" } }      # only the link, never the files
"In use: $($names -join ', ')"
# the emojis with which a skill is chosen in Discord; without Python, Pillow or a bot the skills work all the same
$old = $ErrorActionPreference; $ErrorActionPreference = "Continue"
if (Get-Command python -ErrorAction SilentlyContinue) { & python (Join-Path (Split-Path $PSScriptRoot) "python\skill_emojis.py") --skills $Target 2>&1 | ForEach-Object { "Emojis: $_" } }
$ErrorActionPreference = $old; $global:LASTEXITCODE = 0
