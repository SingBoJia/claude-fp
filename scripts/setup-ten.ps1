# Create claude01..claude10: ten isolated Firefox profiles with stable, distinct prefs.
$ErrorActionPreference = 'Stop'
$ffRoot = Join-Path $env:APPDATA 'Mozilla\Firefox'
$profilesDir = Join-Path $ffRoot 'Profiles'
$iniPath = Join-Path $ffRoot 'profiles.ini'

# index, languages, hardwareConcurrency, webrtc(proxy|off)
# cores are unique across the ten so the stable hash never collides
$plan = @(
  @{ i = 1;  lang = 'en-US,en';          cores = 4;  rtc = 'proxy' },
  @{ i = 2;  lang = 'en-GB,en';          cores = 6;  rtc = 'proxy' },
  @{ i = 3;  lang = 'en-CA,en-US,en';    cores = 10; rtc = 'off'   },
  @{ i = 4;  lang = 'en-US,en';          cores = 12; rtc = 'proxy' },
  @{ i = 5;  lang = 'en-AU,en';          cores = 14; rtc = 'proxy' },
  @{ i = 6;  lang = 'en-US,en';          cores = 16; rtc = 'off'   },
  @{ i = 7;  lang = 'en-IE,en';          cores = 20; rtc = 'proxy' },
  @{ i = 8;  lang = 'en-NZ,en';          cores = 24; rtc = 'proxy' },
  @{ i = 9;  lang = 'en-US,en';          cores = 28; rtc = 'off'   },
  @{ i = 10; lang = 'en-GB,en';          cores = 32; rtc = 'proxy' }
)

$ini = Get-Content -Raw $iniPath
$profileNo = ([regex]::Matches($ini, '\[Profile(\d+)\]') | ForEach-Object { [int]$_.Groups[1].Value } | Measure-Object -Maximum).Maximum

foreach ($p in $plan) {
  $name = 'claude{0:D2}' -f $p.i
  $dir = Join-Path $profilesDir $name
  New-Item -ItemType Directory -Force $dir | Out-Null

  $rtc = if ($p.rtc -eq 'off') {
    'user_pref("media.peerconnection.enabled", false);'
  } else {
    @'
user_pref("media.peerconnection.enabled", true);
user_pref("media.peerconnection.ice.proxy_only", true);
user_pref("media.peerconnection.ice.default_address_only", true);
user_pref("media.peerconnection.ice.no_host", true);
'@
  }

  $userJs = @"
// $name - stable profile, no machine-name leakage
user_pref("intl.accept_languages", "$($p.lang)");
user_pref("intl.locale.requested", "en-US");
user_pref("dom.maxHardwareConcurrency", $($p.cores));
// never publish a real device name to Mozilla / any sync service
user_pref("identity.fxaccounts.account.device.name", "Firefox");
$rtc
user_pref("privacy.trackingprotection.enabled", true);
user_pref("privacy.trackingprotection.socialtracking.enabled", true);
user_pref("network.trr.mode", 5);
user_pref("network.dns.disablePrefetch", true);
user_pref("network.prefetch-next", false);
user_pref("toolkit.telemetry.enabled", false);
user_pref("datareporting.healthreport.uploadEnabled", false);
user_pref("app.shield.optoutstudies.enabled", false);
user_pref("app.normandy.enabled", false);
user_pref("browser.formfill.enable", false);
"@
  Set-Content -Path (Join-Path $dir 'user.js') -Value $userJs -Encoding UTF8

  if ($ini -notmatch [regex]::Escape("Path=Profiles/$name")) {
    $profileNo++
    $entry = "`r`n[Profile$profileNo]`r`nName=$name`r`nIsRelative=1`r`nPath=Profiles/$name`r`n"
    Add-Content -Path $iniPath -Value $entry -Encoding ASCII
    $ini += $entry
  }
  "created: $name  (lang=$($p.lang), cores=$($p.cores), rtc=$($p.rtc))"
}

"profiles.ini entries: " + ([regex]::Matches((Get-Content -Raw $iniPath), 'Path=Profiles/claude\d\d').Count)
