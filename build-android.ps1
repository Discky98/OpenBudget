param(
  [ValidateSet('arm64-v8a','armeabi-v7a','x86_64','all')]
  [string]$Architecture = 'arm64-v8a',
  [switch]$UseExistingBuild
)
$ErrorActionPreference = 'Stop'
Push-Location $PSScriptRoot
try {
  if (-not $UseExistingBuild) {
    flutter build apk --release --split-per-abi
    if ($LASTEXITCODE -ne 0) { throw 'Android release build failed' }
  }
  $targets = if ($Architecture -eq 'all') {
    'arm64-v8a','armeabi-v7a','x86_64'
  } else { $Architecture }
  New-Item -ItemType Directory -Force -Path dist | Out-Null
  foreach ($abi in $targets) {
    $source = Get-Item -LiteralPath "build/app/outputs/flutter-apk/app-$abi-release.apk"
    if ($source.Length -gt 50MB) { throw "Unexpected package size for $abi" }
    $apk = Copy-Item -LiteralPath $source.FullName -Destination "dist/OpenBudget-$abi.apk" -PassThru
    [PSCustomObject]@{File=$apk.Name; MB=[math]::Round($apk.Length/1000000,2); SHA256=(Get-FileHash $apk.FullName).Hash}
  }
} finally {
  Pop-Location
}
