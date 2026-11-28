# Launch one of the ten isolated profiles: -Index 1..10
param([Parameter(Mandatory=$true)][ValidateRange(1,10)][int]$Index)
$name = 'claude{0:D2}' -f $Index
$profile = Join-Path $env:APPDATA "Mozilla\Firefox\Profiles\$name"
if (-not (Test-Path $profile)) { throw "profile missing: $profile (run setup-ten.ps1 first)" }
Start-Process -FilePath 'C:\Program Files\Mozilla Firefox\firefox.exe' `
  -ArgumentList @('-no-remote', '-profile', $profile)
"launched: $name -> $profile"
