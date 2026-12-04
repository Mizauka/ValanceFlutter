<#
.SYNOPSIS
  Syncs valance_ui, valence_pkpd, and valence_drug_data_list refs in
  ValanceFlutter/pubspec.yaml, regenerates a CI-clean pubspec.lock (with
  pubspec_overrides.yaml temporarily moved aside), and runs analyze + tests.

.EXAMPLE
  .\scripts\bump.ps1              # Pin latest git tag (fallback HEAD SHA) of each sibling repo
  .\scripts\bump.ps1 -Sha         # Pin exact HEAD SHAs (nightly mode)
  .\scripts\bump.ps1 -Commit      # Also commit pubspec.yaml + pubspec.lock
#>
param(
  [switch]$Sha,
  [switch]$Commit,
  [switch]$SkipTests
)

$ErrorActionPreference = 'Stop'
$rootDir = Split-Path -Parent $PSScriptRoot
Push-Location $rootDir

try {
  function Resolve-RepoRef([string]$repoPath) {
    if (-not $Sha) {
      $tag = (git -C $repoPath describe --tags --abbrev=0 2>$null)
      if ($LASTEXITCODE -eq 0 -and -not [string]::IsNullOrWhiteSpace($tag)) {
        return $tag.Trim()
      }
    }
    return (git -C $repoPath rev-parse HEAD).Trim()
  }

  $uiRef = Resolve-RepoRef '..\ValanceUIFlutter'
  $pkpdRef = Resolve-RepoRef '..\ValencePKPD'
  $dataRef = Resolve-RepoRef '..\ValenceDrugDataList'

  $modeLabel = if ($Sha) { 'sha' } else { 'tag' }
  Write-Host "Pinning dependency refs ($modeLabel mode):"
  Write-Host "  valance_ui             -> $uiRef"
  Write-Host "  valence_pkpd           -> $pkpdRef"
  Write-Host "  valence_drug_data_list -> $dataRef"

  $pubspecPath = Join-Path $rootDir 'pubspec.yaml'
  $content = Get-Content -Path $pubspecPath -Raw -Encoding UTF8

  function Replace-GitRef([string]$text, [string]$pkg, [string]$ref) {
    $pattern = "(?m)(  ${pkg}:\r?\n    git:\r?\n      url: [^\r\n]+\r?\n      ref: )[^\r\n]+"
    $updated = [regex]::Replace($text, $pattern, "`${1}$ref", 1)
    if ($updated -eq $text -and ($text -notmatch "(?m)  ${pkg}:[\s\S]*?ref: $([regex]::Escape($ref))\b")) {
      throw "Failed to locate git ref block for $pkg"
    }
    return $updated
  }

  $content = Replace-GitRef $content 'valance_ui' $uiRef
  $content = Replace-GitRef $content 'valence_pkpd' $pkpdRef
  $content = Replace-GitRef $content 'valence_drug_data_list' $dataRef
  [System.IO.File]::WriteAllText($pubspecPath, $content, (New-Object System.Text.UTF8Encoding($false)))

  $hadOverrides = Test-Path 'pubspec_overrides.yaml'
  if ($hadOverrides) {
    Move-Item 'pubspec_overrides.yaml' 'pubspec_overrides.yaml.bump.bak' -Force
  }
  try {
    flutter pub get
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    flutter analyze
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    if (-not $SkipTests) {
      flutter test
      if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    }
  } finally {
    if ($hadOverrides -and (Test-Path 'pubspec_overrides.yaml.bump.bak')) {
      Move-Item 'pubspec_overrides.yaml.bump.bak' 'pubspec_overrides.yaml' -Force
    }
  }

  if ($Commit) {
    git add pubspec.yaml pubspec.lock
    git commit -m "chore(deps): bump ui ($uiRef), pkpd ($pkpdRef), data ($dataRef)"
  }

  Write-Host 'Done! pubspec.yaml and pubspec.lock are verified and CI-ready.'
} finally {
  Pop-Location
}
