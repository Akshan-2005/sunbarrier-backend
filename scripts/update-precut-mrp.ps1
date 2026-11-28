param([Parameter(Mandatory = $true)][string]$WorkbookPath)

$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.IO.Compression

if (-not (Test-Path -LiteralPath $WorkbookPath)) {
  throw "Workbook not found: $WorkbookPath"
}

$repoRoot = Split-Path -Parent $PSScriptRoot
$catalogPath = Join-Path $repoRoot "src\data\precutCatalog.json"
$archiveStream = [IO.File]::Open((Resolve-Path -LiteralPath $WorkbookPath).Path, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::ReadWrite)
$archive = [IO.Compression.ZipArchive]::new($archiveStream, [IO.Compression.ZipArchiveMode]::Read, $false)

function Read-ZipXml([string]$Path) {
  $entry = $archive.GetEntry($Path)
  if (-not $entry) { return $null }
  $reader = [IO.StreamReader]::new($entry.Open())
  try { return [xml]$reader.ReadToEnd() } finally { $reader.Dispose() }
}

function Get-CellText($Cell, $SharedStrings) {
  $valueNode = $Cell.SelectSingleNode('./*[local-name()="v"]')
  if ($Cell.GetAttribute('t') -eq 's' -and $valueNode) { return $SharedStrings[[int]$valueNode.InnerText] }
  $inlineText = $Cell.SelectNodes('./*[local-name()="is"]//*[local-name()="t"]')
  if ($inlineText.Count -gt 0) { return (($inlineText | ForEach-Object { $_.InnerText }) -join '') }
  if ($valueNode) { return $valueNode.InnerText }
  return ''
}

function Get-ModelKey([string]$Brand, [string]$Model) {
  $brandKey = [regex]::Replace($Brand.ToUpperInvariant(), '[^A-Z0-9]', '')
  $modelKey = [regex]::Replace($Model.ToUpperInvariant(), '[^A-Z0-9]', '')
  if ($brandKey -eq 'LAMBORGINI') { $brandKey = 'LAMBORGHINI' }
  return "$brandKey|$modelKey"
}

try {
  $sheet = Read-ZipXml 'xl/worksheets/sheet1.xml'
  $sharedXml = Read-ZipXml 'xl/sharedStrings.xml'
  if (-not $sheet -or -not $sharedXml) { throw 'The workbook is missing the expected worksheet data.' }

  $sharedStrings = @()
  foreach ($item in $sharedXml.SelectNodes('//*[local-name()="si"]')) {
    $sharedStrings += (($item.SelectNodes('.//*[local-name()="t"]') | ForEach-Object { $_.InnerText }) -join '')
  }

  $pricesByModel = @{}
  $make = ''
  foreach ($row in $sheet.SelectNodes('//*[local-name()="sheetData"]/*[local-name()="row"]')) {
    $cells = @{}
    foreach ($cell in $row.SelectNodes('./*[local-name()="c"]')) {
      $columnName = ([regex]::Match($cell.GetAttribute('r'), '^[A-Z]+')).Value
      $cells[$columnName] = Get-CellText $cell $sharedStrings
    }

    if (([string]$cells.F).Trim() -match '^(?i)MRP$' -or ([string]$cells.C).Trim() -match '^(?i)MODEL$') { continue }
    if (-not [string]::IsNullOrWhiteSpace([string]$cells.B)) { $make = ([string]$cells.B).Trim() }
    $modelName = ([string]$cells.C).Trim()
    $mrpText = ([string]$cells.F).Trim()
    if (-not $make -or -not $modelName -or -not $mrpText) { continue }
    if ($mrpText -notmatch '^\d+(?:\.\d+)?$') { throw "Invalid MRP '$mrpText' for $make $modelName." }

    $key = Get-ModelKey $make $modelName
    $mrp = [decimal]::Parse($mrpText, [Globalization.CultureInfo]::InvariantCulture)
    if ($pricesByModel.ContainsKey($key) -and $pricesByModel[$key] -ne $mrp) {
      throw "Conflicting MRPs found for $make $modelName."
    }
    $pricesByModel[$key] = $mrp
  }

  $catalog = Get-Content -LiteralPath $catalogPath -Raw | ConvertFrom-Json
  $matchedKeys = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
  $updatedModels = 0
  foreach ($brand in $catalog.brands) {
    foreach ($model in $brand.models) {
      $key = Get-ModelKey $brand.name $model.name
      if (-not $pricesByModel.ContainsKey($key)) { continue }
      $model.interiorPrice = $pricesByModel[$key]
      $model.interiorPriceHasAsterisk = $false
      [void]$matchedKeys.Add($key)
      $updatedModels++
    }
  }

  $unmatchedPriceKeys = @($pricesByModel.Keys | Where-Object { -not $matchedKeys.Contains($_) })
  if ($unmatchedPriceKeys.Count -gt 0) {
    throw "MRP rows did not match catalog models: $($unmatchedPriceKeys -join ', ')"
  }

  $json = ConvertTo-Json -InputObject $catalog -Depth 100
  [IO.File]::WriteAllText($catalogPath, $json + [Environment]::NewLine, [Text.UTF8Encoding]::new($false))
  Write-Output "Updated MRP for $updatedModels models. Models without an MRP were left unchanged."
}
finally {
  $archive.Dispose()
  $archiveStream.Dispose()
}
