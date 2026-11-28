param([Parameter(Mandatory = $true)][string]$WorkbookPath)
$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.IO.Compression.FileSystem
if (-not (Test-Path -LiteralPath $WorkbookPath)) { throw "Workbook not found: $WorkbookPath" }
$repoRoot = Split-Path -Parent $PSScriptRoot
$dataDirectory = Join-Path $repoRoot "src\data"
$brandImageDirectory = Join-Path $repoRoot "public\assets\precut\brands"
$kitImageDirectory = Join-Path $repoRoot "public\assets\precut\kits"
New-Item -ItemType Directory -Force -Path $dataDirectory, $brandImageDirectory, $kitImageDirectory | Out-Null
$archive = [IO.Compression.ZipFile]::OpenRead((Resolve-Path -LiteralPath $WorkbookPath).Path)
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
function ConvertTo-Slug([string]$Value) {
  $slug = $Value.ToLowerInvariant() -replace '[^a-z0-9]+', '-'
  return $slug.Trim('-')
}
function Get-PriceValue([string]$Text) {
  $match = [regex]::Match($Text, '(?:₹\s*)?([0-9][0-9,]*(?:\.[0-9]{1,2})?)')
  if (-not $match.Success) { return $null }
  return [decimal]($match.Groups[1].Value -replace ',', '')
}
function Clean-ProductName([string]$Value) {
  $name = ($Value -replace '^(?i)(Best Seller|New|New Arrival)\s+', '').Trim()
  $words = @($name -split '\s+' | Where-Object { $_ })
  for ($count = [Math]::Floor($words.Count / 2); $count -ge 2; $count--) {
    $first = ($words[0..($count - 1)] -join ' ').ToLowerInvariant()
    $second = ($words[$count..((2 * $count) - 1)] -join ' ').ToLowerInvariant()
    if ($first -eq $second) {
      $tail = @()
      if ($words.Count -gt (2 * $count)) { $tail = $words[(2 * $count)..($words.Count - 1)] }
      return ((@($words[0..($count - 1)]) + $tail) -join ' ').Trim()
    }
  }
  return $name
}
function Copy-ZipImage([string]$EntryPath, [string]$Destination) {
  $entry = $archive.GetEntry($EntryPath)
  if (-not $entry) { return $false }
  $source = $entry.Open(); $target = [IO.File]::Create($Destination)
  try { $source.CopyTo($target) } finally { $target.Dispose(); $source.Dispose() }
  return $true
}
try {
  $sheet = Read-ZipXml 'xl/worksheets/sheet1.xml'
  $sharedXml = Read-ZipXml 'xl/sharedStrings.xml'
  $sharedStrings = @()
  if ($sharedXml) { foreach ($item in $sharedXml.SelectNodes('//*[local-name()="si"]')) { $sharedStrings += (($item.SelectNodes('.//*[local-name()="t"]') | ForEach-Object { $_.InnerText }) -join '') } }
  $sheetRelationships = Read-ZipXml 'xl/worksheets/_rels/sheet1.xml.rels'
  $relationshipTargets = @{}
  foreach ($relationship in $sheetRelationships.SelectNodes('//*[local-name()="Relationship"]')) { $relationshipTargets[$relationship.GetAttribute('Id')] = $relationship.GetAttribute('Target') }
  $carPhotoByRow = @{}
  foreach ($link in $sheet.SelectNodes('//*[local-name()="hyperlink"]')) {
    if ($link.GetAttribute('ref') -notmatch '^E(\d+)$') { continue }
    $rid = $link.GetAttribute('id', 'http://schemas.openxmlformats.org/officeDocument/2006/relationships')
    $carPhotoByRow[[int]$Matches[1]] = $relationshipTargets[$rid]
  }
  $drawing = Read-ZipXml 'xl/drawings/drawing1.xml'
  $drawingRelationships = Read-ZipXml 'xl/drawings/_rels/drawing1.xml.rels'
  $drawingTargets = @{}
  foreach ($relationship in $drawingRelationships.SelectNodes('//*[local-name()="Relationship"]')) { $drawingTargets[$relationship.GetAttribute('Id')] = $relationship.GetAttribute('Target') }
  $pictureByCell = @{}
  foreach ($anchor in $drawing.SelectNodes('//*[local-name()="twoCellAnchor"] | //*[local-name()="oneCellAnchor"] | //*[local-name()="absoluteAnchor"]')) {
    $from = $anchor.SelectSingleNode('./*[local-name()="from"]'); if (-not $from) { continue }
    $columnNode = $from.SelectSingleNode('./*[local-name()="col"]'); $rowNode = $from.SelectSingleNode('./*[local-name()="row"]')
    $picture = $anchor.SelectSingleNode('.//*[local-name()="blip"]')
    if (-not $columnNode -or -not $rowNode -or -not $picture) { continue }
    $rid = $picture.GetAttribute('embed', 'http://schemas.openxmlformats.org/officeDocument/2006/relationships')
    $target = $drawingTargets[$rid]; if (-not $target) { continue }
    $rowNumber = [int]$rowNode.InnerText + 1; $columnNumber = [int]$columnNode.InnerText + 1
    $pictureByCell["$rowNumber|$columnNumber"] = 'xl/' + $target.Replace('../', '')
  }
  $brands = [System.Collections.Generic.List[object]]::new()
  $brandIndex = [System.Collections.Generic.Dictionary[string, object]]::new([StringComparer]::OrdinalIgnoreCase)
  $seenModels = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
  $copiedKitImages = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
  $make = ''; $missingCarPhotos = 0; $missingKitImages = 0
  foreach ($row in $sheet.SelectNodes('//*[local-name()="sheetData"]/*[local-name()="row"]')) {
    $rowNumber = [int]$row.GetAttribute('r'); $cells = @{}
    foreach ($cell in $row.SelectNodes('./*[local-name()="c"]')) {
      $columnName = ([regex]::Match($cell.GetAttribute('r'), '^[A-Z]+')).Value
      $cells[$columnName] = Get-CellText $cell $sharedStrings
    }
    if (([string]$cells.A).Trim() -eq 'MODEL') { continue }
    if (-not [string]::IsNullOrWhiteSpace([string]$cells.A)) { $make = ([string]$cells.A).Trim() }
    $modelName = ([string]$cells.B).Trim()
    if (-not $make -or -not $modelName -or -not $seenModels.Add("$make|$modelName")) { continue }
    if (-not $brandIndex.ContainsKey($make)) {
      $brand = [ordered]@{ id = ConvertTo-Slug $make; name = $make; logoUrl = $null; models = [System.Collections.Generic.List[object]]::new(); sourceLogo = $null }
      $brandIndex.Add($make, $brand); $brands.Add($brand)
    }
    $brand = $brandIndex[$make]
    if (-not $brand.sourceLogo) {
      $logoCell = "$rowNumber|6"
      if (-not $pictureByCell.ContainsKey($logoCell) -and $pictureByCell.ContainsKey("$($rowNumber - 1)|6")) { $logoCell = "$($rowNumber - 1)|6" }
      if ($pictureByCell.ContainsKey($logoCell)) { $brand.sourceLogo = $pictureByCell[$logoCell] }
    }
    $basePriceText = ([string]$cells.D).Trim(); $interiorPrice = Get-PriceValue $basePriceText
    $carPhotoUrl = $carPhotoByRow[$rowNumber]; if (-not $carPhotoUrl) { $missingCarPhotos++ }
    $kits = [System.Collections.Generic.List[object]]::new()
    for ($offset = 0; $offset -lt 8; $offset++) {
      $columnNumber = 7 + $offset; $columnName = [string][char]([int][char]'A' + $columnNumber - 1)
      $kitText = ([string]$cells[$columnName]).Trim(); if (-not $kitText) { continue }
      $priceMatch = [regex]::Match($kitText, '₹\s*[0-9][0-9,]*(?:\.[0-9]{1,2})?')
      $kitPrice = Get-PriceValue $kitText
      $kitNameText = if ($priceMatch.Success) { $kitText.Substring(0, $priceMatch.Index).Trim() } else { ($kitText -split '\r?\n')[0].Trim() }
      $badge = $null; if ($kitNameText -match '^(?i)(Best Seller|New|New Arrival)\s+') { $badge = $Matches[1] }
      $kitName = Clean-ProductName $kitNameText
      if ($kitName -match '(?i)\bexterior\s+precut\b') { continue }
      $status = 'available'
      if ($kitText -match '(?i)not available') { $status = 'not-available' } elseif ($kitText -match '(?i)coming soon') { $status = 'coming-soon' }
      if ($status -eq 'not-available' -and $kitText -match '(?i)ultra\s*guard') { $kitName = 'Not available for this vehicle' }
      $imageCell = "$rowNumber|$columnNumber"; $kitImageUrl = $null
      if ($pictureByCell.ContainsKey($imageCell)) {
        $mediaPath = $pictureByCell[$imageCell]; $fileName = [IO.Path]::GetFileName($mediaPath)
        if ($copiedKitImages.Add($fileName)) { [void](Copy-ZipImage $mediaPath (Join-Path $kitImageDirectory $fileName)) }
        $kitImageUrl = "/assets/precut/kits/$fileName"
      } elseif ($status -eq 'available') { $missingKitImages++ }
      $kits.Add([ordered]@{ id = ConvertTo-Slug "$make-$modelName-$columnName"; name = $kitName; badge = $badge; price = $kitPrice; priceHasAsterisk = $kitText.Contains('*'); imageUrl = $kitImageUrl; status = $status })
    }
    $brand.models.Add([ordered]@{
      id = ConvertTo-Slug "$make-$modelName"
      name = $modelName
      carImageUrl = $carPhotoUrl
      interiorAvailable = ([string]$cells.C).Contains('✅')
      interiorPrice = $interiorPrice
      interiorPriceHasAsterisk = $basePriceText.Contains('*')
      kits = $kits
    })
  }
  foreach ($brand in $brands) {
    if (-not $brand.sourceLogo) { continue }
    $entry = $archive.GetEntry($brand.sourceLogo); if (-not $entry) { continue }
    $fileName = $brand.id + [IO.Path]::GetExtension($entry.Name).ToLowerInvariant()
    if (Copy-ZipImage $brand.sourceLogo (Join-Path $brandImageDirectory $fileName)) { $brand.logoUrl = "/assets/precut/brands/$fileName" }
    $brand.Remove('sourceLogo')
  }
  $catalog = [ordered]@{ brands = @($brands.ToArray()) }
  $json = ConvertTo-Json -InputObject $catalog -Depth 16
  [IO.File]::WriteAllText((Join-Path $dataDirectory 'precutCatalog.json'), $json, [Text.UTF8Encoding]::new($false))
  $modelCount = ($brands | ForEach-Object { $_.models.Count } | Measure-Object -Sum).Sum
  $kitCount = ($brands | ForEach-Object { $_.models } | ForEach-Object { $_.kits.Count } | Measure-Object -Sum).Sum
  $logoCount = @($brands | Where-Object { $_.logoUrl }).Count
  Write-Output "Imported $modelCount unique models and $kitCount precut variants across $($brands.Count) brands. Logos: $logoCount; car photos missing: $missingCarPhotos; available precut images missing: $missingKitImages."
} finally { $archive.Dispose() }
