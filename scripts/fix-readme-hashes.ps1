# Recompute stable hashes from reports and write them into the README table.
$root = Split-Path $PSScriptRoot -Parent
$rep = Join-Path $root 'README.md'
$fields = 'ua','appVersion','platform','oscpu','buildID','languages','language','hardwareConcurrency',
          'deviceMemory','maxTouchPoints','plugins','doNotTrack','cookieEnabled','timezone','tzOffsetMinutes',
          'screen','dpr','webgl','fonts','rtc'

function Get-Stable([string]$label) {
  $f = Get-ChildItem (Join-Path $root 'reports') -Filter "$label`__*.json" | Sort-Object LastWriteTime -Descending | Select-Object -First 1
  if (-not $f) { return $null }
  $j = Get-Content -Raw $f.FullName | ConvertFrom-Json
  $o = [ordered]@{}
  foreach ($k in $fields) { $o[$k] = $j.data.$k }
  $s = ($o | ConvertTo-Json -Compress -Depth 6)
  $h = [Security.Cryptography.SHA256]::Create().ComputeHash([Text.Encoding]::UTF8.GetBytes($s))
  ([BitConverter]::ToString($h) -replace '-', '').ToLower()
}

$bt = [string][char]96
$lines = Get-Content $rep
for ($i = 0; $i -lt $lines.Count; $i++) {
  if ($lines[$i] -match '^\| (claude\d\d) \|') {
    $label = $Matches[1]
    $h = Get-Stable $label
    if ($h) {
      $short = $h.Substring(0, 16) + [char]0x2026
      $parts = $lines[$i] -split '\|'
      $parts[2] = " $bt$short$bt "
      $lines[$i] = ($parts -join '|')
    }
  }
}
Set-Content -Path $rep -Value $lines -Encoding UTF8
Select-String -Path $rep -Pattern '^\| claude\d\d' | ForEach-Object { $_.Line }
