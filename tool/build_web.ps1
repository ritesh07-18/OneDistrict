# Builds the OneDistrict web bundle with the Supabase/Razorpay config baked in.
#
# WHY: on web the app reads its config from --dart-define (Hostinger blocks
# serving the bundled .env asset with HTTP 403). Building plain
# "flutter build web --release" ships an empty config, which makes the site
# crash at startup and show a BLANK/WHITE SCREEN.
#
# Usage:  pwsh tool/build_web.ps1
# After a successful build, copy build/web/* to the repo root (deploy dir):
#   Copy-Item -Path build\web\* -Destination . -Recurse -Force -Exclude .last_build_id

$envFile = Join-Path (Split-Path -Parent $PSScriptRoot) ".env"
if (-not (Test-Path $envFile)) {
  Write-Error ".env not found next to this script. Refusing to build with empty config."
  exit 1
}

$vals = @{}
foreach ($line in Get-Content $envFile) {
  if ($line -match "^([A-Z0-9_]+)=") {
    $vals[$matches[1]] = $line.Substring($matches[1].Length + 1)
  }
}

foreach ($need in @("SUPABASE_URL", "SUPABASE_ANON_KEY", "RAZORPAY_KEY_ID", "MAPBOX_ACCESS_TOKEN")) {
  if (-not $vals.ContainsKey($need) -or [string]::IsNullOrWhiteSpace($vals[$need])) {
    Write-Error "Missing '$need' in .env. Refusing to build with empty config."
    exit 1
  }
}

Push-Location (Split-Path -Parent $PSScriptRoot)
try {
  flutter build web --release `
    --dart-define="SUPABASE_URL=$($vals['SUPABASE_URL'])" `
    --dart-define="SUPABASE_ANON_KEY=$($vals['SUPABASE_ANON_KEY'])" `
    --dart-define="RAZORPAY_KEY_ID=$($vals['RAZORPAY_KEY_ID'])" `
    --dart-define="MAPBOX_ACCESS_TOKEN=$($vals['MAPBOX_ACCESS_TOKEN'])"
  if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
} finally {
  Pop-Location
}

Write-Host "Build OK. Sanity check:"
$js = Get-Content "build\web\main.dart.js" -Raw
Write-Host "  supabase url baked in : $($js.Contains($vals['SUPABASE_URL']))"
Write-Host "  razorpay key baked in : $($js.Contains($vals['RAZORPAY_KEY_ID']))"