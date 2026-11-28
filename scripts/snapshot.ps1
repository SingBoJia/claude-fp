# 归档一个 Firefox 配置（默认 claude1），用于保存第一次的指纹与登录态
param(
  [string]$Name = 'claude1',
  [string]$ProfilePath = "$env:APPDATA\Mozilla\Firefox\Profiles\fgaoqntp.default-release"
)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$bk = Join-Path $root 'backups'
New-Item -ItemType Directory -Force $bk | Out-Null
$ts = Get-Date -Format 'yyyyMMdd-HHmmss'
$stage = Join-Path $env:TEMP "ffsnap_$Name-$ts"
robocopy $ProfilePath $stage /E /XD cache2 startupCache shader-cache datareporting crashes minidumps bookmarkbackups /NFL /NDL /NJH /NJS /NP | Out-Null
$zip = Join-Path $bk "$Name-$ts.zip"
Compress-Archive -Path (Join-Path $stage '*') -DestinationPath $zip -CompressionLevel Optimal
$hash = (Get-FileHash $zip -Algorithm SHA256).Hash
@{
  name = $Name
  source = $ProfilePath
  createdAt = (Get-Date).ToString('s')
  archive = $zip
  sha256 = $hash
  sizeMB = [math]::Round((Get-Item $zip).Length / 1MB, 1)
} | ConvertTo-Json | Set-Content (Join-Path $bk "$Name-$ts.manifest.json") -Encoding UTF8
"archived: $zip"
"sha256  : $hash"
