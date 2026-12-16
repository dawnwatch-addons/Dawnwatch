# Sends dist/Dawnwatch-<version>.zip to CurseForge as a new file of the project (.github/workflows/release.yml runs
# it after the GitHub release). It reads from the environment:
#   VERSION          the version, as in Dawnwatch.toc
#   CF_API_TOKEN     an upload token from the project owner's CurseForge account (a repository secret). If it is
#                    missing, the script says so and stops without failing, so a release never waits for it.
#   CF_PROJECT_ID    the CurseForge project's id
#   CF_RELEASE_TYPE  release, beta or alpha ; release when not set
#   CF_GAME_VERSION  CurseForge's game version, by name (1.60.1) or id ; when not set, from the TOC's Interface
# CurseForge's upload API: https://support.curseforge.com/en/support/solutions/articles/9000197321-curseforge-api
# The token goes in a header only, and nothing here prints it.
$ErrorActionPreference = "Stop"

if (-not $env:CF_API_TOKEN) {
	Write-Host "::warning::The repository has no CF_API_TOKEN secret, so nothing was sent to CurseForge."
	exit 0
}
$version = $env:VERSION
$zip = "dist/Dawnwatch-$version.zip"
if (-not (Test-Path $zip)) { throw "There is no $zip to send." }
$releaseType = if ($env:CF_RELEASE_TYPE) { $env:CF_RELEASE_TYPE.Trim().ToLowerInvariant() } else { "release" }
if ($releaseType -notin @("release", "beta", "alpha")) {
	throw "CF_RELEASE_TYPE is '$releaseType': it must be release, beta or alpha."
}

$api = "https://wow.curseforge.com/api"
$headers = @{ "X-Api-Token" = $env:CF_API_TOKEN }

# The game version. The TOC's Interface reads major, minor, patch: 16001 is 1.60.1.
$want = "$env:CF_GAME_VERSION".Trim()
if (-not $want) {
	$line = Select-String -Path addons/Dawnwatch/Dawnwatch.toc -Pattern '^## Interface:\s*(\d+)' | Select-Object -First 1
	if (-not $line) { throw "Dawnwatch.toc has no '## Interface:' line." }
	$interface = [int]$line.Matches[0].Groups[1].Value
	$want = "{0}.{1}.{2}" -f [math]::Floor($interface / 10000), [math]::Floor(($interface % 10000) / 100), ($interface % 100)
}
$versions = Invoke-RestMethod -Uri "$api/game/versions" -Headers $headers
$found = @($versions | Where-Object { "$($_.id)" -eq $want -or $_.name -eq $want })
if ($found.Count -gt 1) {
	# another game of CurseForge's has a version of that name too : WoW Forever's is the one wanted
	$types = Invoke-RestMethod -Uri "$api/game/version-types" -Headers $headers
	$forever = @($types | Where-Object { "$($_.name) $($_.slug)" -match 'forever' } | ForEach-Object { $_.id })
	$found = @($found | Where-Object { $forever -contains $_.gameVersionTypeID })
}
if ($found.Count -ne 1) {
	$named = ($versions | Where-Object { $_.name -like "1.*" } | ForEach-Object { "$($_.name) (id $($_.id), type $($_.gameVersionTypeID))" }) -join "; "
	throw "CurseForge has $($found.Count) game versions that fit '$want'. Set the repository variable CF_GAME_VERSION to the right one's id. Versions starting 1.: $named"
}
$game = $found[0]
Write-Host "Game version: $($game.name) (id $($game.id)); release type: $releaseType"

# The changelog : the CurseForge one written for this version, else the Discord note, else the bare version.
$notes = @("docs/dawnwatch-curseforge-changelog-$version.md", "docs/dawnwatch-discord-$version.md") |
	Where-Object { Test-Path $_ } | Select-Object -First 1
$changelog = if ($notes) { Get-Content -Raw -Encoding utf8 $notes } else { "Dawnwatch $version" }
if ($notes) { Write-Host "Changelog from $notes" } else { Write-Host "No changelog file for $version" }

$metadata = @{
	changelog     = $changelog
	changelogType = "markdown"
	displayName   = "Dawnwatch $version"
	gameVersions  = @([int]$game.id)
	releaseType   = $releaseType
} | ConvertTo-Json -Compress -Depth 3

$answer = Invoke-RestMethod -Method Post -Uri "$api/projects/$env:CF_PROJECT_ID/upload-file" -Headers $headers `
	-Form @{ metadata = $metadata; file = Get-Item $zip }
Write-Host "CurseForge took Dawnwatch $version as file $($answer.id) of project $env:CF_PROJECT_ID."
