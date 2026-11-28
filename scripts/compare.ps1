# 汇总 reports 下所有指纹报告：稳定指纹（不含 canvas 等易变项）+ 差异表
param([string]$Dir = (Join-Path (Split-Path $PSScriptRoot -Parent) 'reports'))
$fields = 'ua','appVersion','platform','oscpu','buildID','languages','language','hardwareConcurrency',
          'deviceMemory','maxTouchPoints','plugins','doNotTrack','cookieEnabled','timezone','tzOffsetMinutes',
          'screen','dpr','webgl','fonts','rtc'

function Get-StableHash([string]$file) {
  $j = Get-Content -Raw $file | ConvertFrom-Json
  $o = [ordered]@{}
  foreach ($f in $fields) { $o[$f] = $j.data.$f }
  $s = ($o | ConvertTo-Json -Compress -Depth 6)
  $h = [Security.Cryptography.SHA256]::Create().ComputeHash([Text.Encoding]::UTF8.GetBytes($s))
  ([BitConverter]::ToString($h) -replace '-', '').ToLower()
}

$reports = Get-ChildItem $Dir -Filter '*.json' | Where-Object { $_.Name -ne 'index.json' } | Sort-Object LastWriteTime
$rows = foreach ($r in $reports) {
  $j = Get-Content -Raw $r.FullName | ConvertFrom-Json
  [pscustomobject]@{
    label       = $j.label
    stableHash  = (Get-StableHash $r.FullName)
    languages   = ($j.data.languages -join ',')
    cores       = $j.data.hardwareConcurrency
    rtc         = $j.data.rtc.api
    timezone    = $j.data.timezone
    screen      = $j.data.screen
    file        = $r.Name
  }
}
$rows | Format-Table -AutoSize

"stable-hash groups:"
$rows | Group-Object stableHash | ForEach-Object { "{0} <- {1}" -f $_.Name, (($_.Group.label) -join ', ') }
