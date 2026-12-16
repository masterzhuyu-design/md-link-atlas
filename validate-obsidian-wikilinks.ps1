[CmdletBinding()]
param(
    [string]$VaultRoot
)

$ErrorActionPreference = 'Stop'
$workspace = $PSScriptRoot
if ([string]::IsNullOrWhiteSpace($VaultRoot)) {
    $VaultRoot = Join-Path $workspace 'examples'
}
$VaultRoot = (Get-Item -LiteralPath $VaultRoot).FullName

function Normalize-Key {
    param([string]$Value)
    $key = $Value.Replace('\', '/').Trim().TrimStart('/')
    if ($key.EndsWith('.md', [System.StringComparison]::OrdinalIgnoreCase)) {
        $key = $key.Substring(0, $key.Length - 3)
    }
    return $key.ToLowerInvariant()
}

$allFiles = Get-ChildItem -LiteralPath $VaultRoot -File -Recurse
$markdownFiles = @($allFiles | Where-Object Extension -eq '.md')
$pathKeys = @{}
$baseKeys = @{}

foreach ($file in $allFiles) {
    $relative = $file.FullName.Substring($VaultRoot.Length).TrimStart('\', '/')
    $relativeKey = Normalize-Key $relative
    $pathKeys[$relativeKey] = $true

    $baseKey = Normalize-Key $file.Name
    if (-not $baseKeys.ContainsKey($baseKey)) {
        $baseKeys[$baseKey] = [System.Collections.Generic.List[string]]::new()
    }
    $baseKeys[$baseKey].Add($relativeKey)
}

$broken = [System.Collections.Generic.List[object]]::new()
$ambiguous = [System.Collections.Generic.List[object]]::new()
$linkCount = 0

foreach ($file in $markdownFiles) {
    $relativeFile = $file.FullName.Substring($VaultRoot.Length).TrimStart('\', '/')
    $relativeDirectory = Split-Path -Parent $relativeFile
    $lines = @(Get-Content -LiteralPath $file.FullName -Encoding UTF8)
    $insideFence = $false

    for ($lineNumber = 0; $lineNumber -lt $lines.Count; $lineNumber++) {
        if ($lines[$lineNumber] -match '^\s*```') {
            $insideFence = -not $insideFence
            continue
        }
        if ($insideFence) {
            continue
        }
        $matches = [regex]::Matches($lines[$lineNumber], '\[\[([^\]]+)\]\]')
        foreach ($match in $matches) {
            $linkCount++
            $raw = $match.Groups[1].Value.Trim()
            $target = ($raw -split '\|', 2)[0].Trim()
            $target = ($target -split '#', 2)[0].Trim()
            if ([string]::IsNullOrWhiteSpace($target) -or $target -match '^[a-z]+://') {
                continue
            }

            $decoded = [System.Uri]::UnescapeDataString($target).Replace('\', '/')
            if ($decoded.StartsWith(((Split-Path -Leaf $VaultRoot) + '/'), [System.StringComparison]::OrdinalIgnoreCase)) {
                $decoded = $decoded.Substring(((Split-Path -Leaf $VaultRoot) + '/').Length)
            }
            $targetKey = Normalize-Key $decoded
            $resolved = $pathKeys.ContainsKey($targetKey)

            if (-not $resolved -and -not [string]::IsNullOrWhiteSpace($relativeDirectory)) {
                $relativeCandidate = Normalize-Key (Join-Path $relativeDirectory $decoded)
                $resolved = $pathKeys.ContainsKey($relativeCandidate)
            }

            if (-not $resolved) {
                $baseKey = Normalize-Key (Split-Path -Leaf $decoded)
                if ($baseKeys.ContainsKey($baseKey)) {
                    $resolved = $true
                    if ($baseKeys[$baseKey].Count -gt 1 -and $decoded -notmatch '[/\\]') {
                        $ambiguous.Add([pscustomobject]@{
                            file = $relativeFile
                            line = $lineNumber + 1
                            target = $target
                            matches = @($baseKeys[$baseKey])
                        })
                    }
                }
            }

            if (-not $resolved) {
                $broken.Add([pscustomobject]@{
                    file = $relativeFile
                    line = $lineNumber + 1
                    target = $target
                })
            }
        }
    }
}

Write-Output "FILES=$($markdownFiles.Count)"
Write-Output "LINKS=$linkCount"
Write-Output "AMBIGUOUS_COUNT=$($ambiguous.Count)"
Write-Output "BROKEN_COUNT=$($broken.Count)"
if ($ambiguous.Count -gt 0) {
    $ambiguous | Select-Object -First 20 | ForEach-Object { Write-Output "AMBIGUOUS: $($_.file):$($_.line) -> $($_.target)" }
}
if ($broken.Count -gt 0) {
    $broken | Select-Object -First 100 | ForEach-Object { Write-Output "BROKEN: $($_.file):$($_.line) -> $($_.target)" }
}
if ($ambiguous.Count -gt 0 -or $broken.Count -gt 0) {
    exit 1
}
exit 0
