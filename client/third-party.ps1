# Collects licence texts of every Rust package linked for one target, including embedded fonts.
param([Parameter(Mandatory)][string]$Metadata, [Parameter(Mandatory)][string]$OutFile)
$ErrorActionPreference = 'Stop'
$meta = Get-Content -LiteralPath $Metadata -Raw | ConvertFrom-Json -AsHashtable
$used = [Collections.Generic.HashSet[string]]::new([string[]]@($meta.resolve.nodes | ForEach-Object { $_.id }))
$texts = [ordered]@{}; $missing = @(); $fonts = 0
function Add-Text([string]$file, [string]$label) {
  $t = [IO.File]::ReadAllText($file).Replace("`r", '').Trim()
  if (-not $texts.Contains($t)) { $texts[$t] = [Collections.Generic.SortedSet[string]]::new() }
  [void]$texts[$t].Add($label)
}
foreach ($p in ($meta.packages | Sort-Object { $_.name }, { $_.version })) {
  if (-not $used.Contains($p.id)) { continue }
  $label = "$($p.name) $($p.version)"; $root = Split-Path $p.manifest_path; $found = $false; $d = $root
  for ($i = 0; $i -lt 3 -and $d -and -not $found; $i++) {
    foreach ($f in (Get-ChildItem -LiteralPath $d -File | Where-Object Name -match '(?i)^(licen[sc]e|copying|notice|copyright)' | Sort-Object Name)) { Add-Text $f.FullName $label; $found = $true }
    $d = Split-Path $d
  }
  if (-not $found) { $missing += "${label}: $($p.license) $($p.repository)" }
  # egui embeds its default fonts, their licences sit next to the font files.
  if (Test-Path -LiteralPath "$root/fonts") {
    foreach ($f in (Get-ChildItem -LiteralPath "$root/fonts" -File -Filter *.txt | Sort-Object Name)) { Add-Text $f.FullName "$label embedded font: $($f.BaseName)"; $fonts++ }
  }
}
if ($fonts -lt 4) { throw "only $fonts embedded font licences found" }
$o = [Text.StringBuilder]::new("Third-party Rust packages and fonts used by this application`n`n")
if ($missing) { [void]$o.Append("Declared licence, no licence file in package:`n" + ($missing -join "`n") + "`n`n") }
foreach ($t in $texts.Keys) { [void]$o.Append(('=' * 78) + "`n" + ($texts[$t] -join ', ') + "`n" + ('-' * 78) + "`n$t`n`n") }
[IO.File]::WriteAllText($OutFile, $o.ToString())
"$($used.Count) packages, $($texts.Count) licence texts, $fonts font licences, $($missing.Count) without file"
