# 创建 claude2 独立配置（账号 2 专用），与 claude1 的指纹做稳定差异。
$ErrorActionPreference = 'Stop'
$ffRoot = Join-Path $env:APPDATA 'Mozilla\Firefox'
$profDir = Join-Path $ffRoot 'Profiles\claude2'

New-Item -ItemType Directory -Force $profDir | Out-Null

$userJs = @'
// claude2 —— 与 claude1 稳定区分的指纹面（不使用随机化，保证每次一致）
user_pref("intl.accept_languages", "en-US,en");
user_pref("intl.locale.requested", "en-US");
// 硬件并发：claude1=32，claude2=8
user_pref("dom.maxHardwareConcurrency", 8);
// WebRTC：claude1 整体关闭；claude2 开启但只允许代理/默认地址
user_pref("media.peerconnection.enabled", true);
user_pref("media.peerconnection.ice.proxy_only", true);
user_pref("media.peerconnection.ice.default_address_only", true);
user_pref("media.peerconnection.ice.no_host", true);
// 跟踪保护：严格
user_pref("privacy.trackingprotection.enabled", true);
user_pref("privacy.trackingprotection.socialtracking.enabled", true);
// DoH 关闭，避免 DNS 出口与代理出口不一致
user_pref("network.trr.mode", 5);
// 关遥测与研究
user_pref("toolkit.telemetry.enabled", false);
user_pref("datareporting.healthreport.uploadEnabled", false);
user_pref("app.shield.optoutstudies.enabled", false);
user_pref("app.normandy.enabled", false);
user_pref("browser.ping-centre.telemetry", false);
// 不记录表单
user_pref("browser.formfill.enable", false);
'@

Set-Content -Path (Join-Path $profDir 'user.js') -Value $userJs -Encoding UTF8

$ini = Join-Path $ffRoot 'profiles.ini'
$txt = Get-Content -Raw $ini
if ($txt -notmatch 'Path=Profiles/claude2') {
  $entry = "`r`n[Profile3]`r`nName=claude2`r`nIsRelative=1`r`nPath=Profiles/claude2`r`n"
  Add-Content -Path $ini -Value $entry -Encoding ASCII
  'profiles.ini: claude2 entry added'
} else {
  'profiles.ini: claude2 entry already present'
}

"profile dir : $profDir"
"user.js     : " + (Test-Path (Join-Path $profDir 'user.js'))
