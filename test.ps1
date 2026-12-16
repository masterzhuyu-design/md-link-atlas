$ErrorActionPreference = 'Stop'
$tool = Join-Path $PSScriptRoot 'validate-obsidian-wikilinks.ps1'
$example = Join-Path $PSScriptRoot 'examples'
function Test-LinkScan {
    param([string]$Folder, [int]$Expected, [string[]]$Checks)
    $output = & pwsh -NoProfile -File $tool -VaultRoot $Folder
    if ($LASTEXITCODE -ne $Expected) { throw "Wrong status: $output" }
    foreach ($check in $Checks) {
        if ($output -notcontains $check) { throw "Missing $check in $output" }
    }
}
Test-LinkScan $example 0 @('FILES=2', 'LINKS=3', 'AMBIGUOUS_COUNT=0', 'BROKEN_COUNT=0')
$temp = Join-Path ([IO.Path]::GetTempPath()) ('mdlinks-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $temp | Out-Null
try {
    foreach ($dir in 'a','b') {
        New-Item -ItemType Directory -Path (Join-Path $temp $dir) | Out-Null
        Set-Content -LiteralPath (Join-Path $temp "$dir/note.md") -Value '# A'
    }
    Set-Content -LiteralPath (Join-Path $temp 'map.md') -Value "[[note]]`n[[missing]]`n[[a/note]]"
    Test-LinkScan $temp 1 @('LINKS=3', 'AMBIGUOUS_COUNT=1', 'BROKEN_COUNT=1', 'BROKEN: map.md:2 -> missing')
    Set-Content -LiteralPath (Join-Path $temp 'map.md') -Value '[[b/note]]'
    Test-LinkScan $temp 0 @('LINKS=1', 'BROKEN_COUNT=0', 'AMBIGUOUS_COUNT=0')
    Write-Output '3 scan scenarios passed'
} finally {
    if ((Split-Path -Leaf $temp) -match '^mdlinks-[a-f0-9]{32}$' -and
        [IO.Path]::GetDirectoryName($temp) -eq [IO.Path]::TrimEndingDirectorySeparator([IO.Path]::GetTempPath())) {
        Remove-Item -LiteralPath $temp -Recurse -Force
    }
}
