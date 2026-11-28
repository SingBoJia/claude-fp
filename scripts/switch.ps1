# 启动指定 Firefox 配置（互不干扰，可同时开）
param([Parameter(Mandatory=$true)][ValidateSet('claude1','claude2')][string]$Name)
$map = @{
  claude1 = "$env:APPDATA\Mozilla\Firefox\Profiles\fgaoqntp.default-release"
  claude2 = "$env:APPDATA\Mozilla\Firefox\Profiles\claude2"
}
$exe = 'C:\Program Files\Mozilla Firefox\firefox.exe'
$profile = $map[$Name]
if (-not (Test-Path $profile)) { throw "profile not found: $profile" }
Start-Process -FilePath $exe -ArgumentList @('-no-remote','-profile',$profile)
"launched: $Name -> $profile"
