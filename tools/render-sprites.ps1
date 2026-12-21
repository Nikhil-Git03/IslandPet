# Renders the pixel sprites defined in Shared/PetSprites.swift to PNGs, so you
# can check the art on Windows and regenerate the app icon.
#   powershell -File tools/render-sprites.ps1
param(
    [string]$Root = (Split-Path $PSScriptRoot -Parent),
    [string]$PreviewOut = (Join-Path (Split-Path $PSScriptRoot -Parent) "docs/sprites.png")
)
Add-Type -AssemblyName System.Drawing

$src = Get-Content (Join-Path $Root "Shared/PetSprites.swift") -Raw

$palette = @{}
foreach ($m in [regex]::Matches($src, '"(.)": Color\(hex: 0x([0-9A-Fa-f]{6})\)')) {
    $palette[$m.Groups[1].Value] = [System.Drawing.ColorTranslator]::FromHtml("#" + $m.Groups[2].Value)
}

function Get-Rows([string]$block) {
    [regex]::Matches($block, '"([^"]+)"') | ForEach-Object { $_.Groups[1].Value }
}
function Get-Block([string]$pattern) {
    $m = [regex]::Match($src, $pattern + '\s*\[(.*?)\]', 'Singleline')
    if (-not $m.Success) { throw "Sprite block not found: $pattern" }
    Get-Rows $m.Groups[1].Value
}

$head = Get-Block 'static let head: \[String\] ='
$body = Get-Block 'static let body: \[String\] ='
$moods = 'idle', 'sleepy', 'hungry', 'happy'
$pets = [ordered]@{}
foreach ($mood in $moods) { $pets[$mood] = @($head) + @(Get-Block "\.$mood\:") + @($body) }
$acc = @{ sleepy = Get-Block 'static let zzz: \[String\] ='; hungry = Get-Block 'static let bone: \[String\] ='; happy = Get-Block 'static let heart: \[String\] =' }

function Draw-Sprite($g, $rows, [int]$x0, [int]$y0, [int]$cell) {
    for ($y = 0; $y -lt $rows.Count; $y++) {
        $row = $rows[$y]
        for ($x = 0; $x -lt $row.Length; $x++) {
            $ch = [string]$row[$x]
            if ($ch -ne '.') {
                if (-not $palette.ContainsKey($ch)) { throw "Unknown palette key '$ch'" }
                $brush = New-Object System.Drawing.SolidBrush $palette[$ch]
                $g.FillRectangle($brush, $x0 + $x * $cell, $y0 + $y * $cell, $cell, $cell)
                $brush.Dispose()
            }
        }
    }
}

# Sanity: every row the same width.
foreach ($k in $pets.Keys) {
    $widths = $pets[$k] | ForEach-Object { $_.Length } | Sort-Object -Unique
    if ($widths.Count -ne 1) { throw "Mood $k has uneven rows: $($widths -join ',')" }
}

# Preview sheet: each mood big, plus island-size (2px/cell) versions on black.
$cell = 16; $pad = 40
$w = $moods.Count * (16 * $cell + $pad) + $pad
$h = 16 * $cell + 2 * $pad + 120
$bmp = New-Object System.Drawing.Bitmap $w, $h
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.Clear([System.Drawing.Color]::Black)
$font = New-Object System.Drawing.Font "Consolas", 16
$i = 0
foreach ($mood in $moods) {
    $x0 = $pad + $i * (16 * $cell + $pad)
    Draw-Sprite $g $pets[$mood] $x0 $pad $cell
    if ($acc.ContainsKey($mood)) { Draw-Sprite $g $acc[$mood] ($x0 + 16 * $cell - 3 * $cell) ($pad - 2 * $cell) ([int]($cell / 2.5)) }
    Draw-Sprite $g $pets[$mood] $x0 (16 * $cell + $pad + 40) 3
    $g.DrawString($mood, $font, [System.Drawing.Brushes]::Gray, ($x0 + 70), (16 * $cell + $pad + 50))
    $i++
}
New-Item -ItemType Directory -Force (Split-Path $PreviewOut) | Out-Null
$bmp.Save($PreviewOut, [System.Drawing.Imaging.ImageFormat]::Png)
$g.Dispose(); $bmp.Dispose()

# Outfits & accessories sheet: dog with each hat, then every accessory.
function Add-Hat($dogRows, $hatRows) {
    $blank = '.' * 16
    $rows = @($blank, $blank, $blank, $blank) + @($dogRows)
    for ($i = 0; $i -lt $hatRows.Count; $i++) {
        $chars = $rows[$i].ToCharArray()
        $top = $hatRows[$i]
        for ($x = 0; $x -lt $top.Length; $x++) { if ($top[$x] -ne '.') { $chars[$x] = $top[$x] } }
        $rows[$i] = -join $chars
    }
    $rows
}
$hats = [ordered]@{ santa = Get-Block 'static let santaHat: \[String\] ='; party = Get-Block 'static let partyHat: \[String\] ='; headphones = Get-Block 'static let headphones: \[String\] ='; winter = Get-Block 'static let winterCoat: \[String\] ='; spring = Get-Block 'static let springCoat: \[String\] ='; monsoon = Get-Block 'static let monsoonCoat: \[String\] ='; autumn = Get-Block 'static let autumnCoat: \[String\] =' }
$accNames = 'heart', 'zzz', 'bone', 'bolt', 'battery', 'house', 'sun', 'paw', 'star', 'diya', 'fireworks', 'note'
$cell = 12
$w2 = 7 * (16 * $cell + 40) + 40
$h2 = 20 * $cell + 80 + 140
$bmp = New-Object System.Drawing.Bitmap ([Math]::Max($w2, 12 * 90 + 40)), $h2
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.Clear([System.Drawing.Color]::Black)
$i = 0
foreach ($hat in $hats.Keys) {
    $x0 = 40 + $i * (16 * $cell + 40)
    Draw-Sprite $g (Add-Hat $pets['happy'] $hats[$hat]) $x0 30 $cell
    $g.DrawString($hat, $font, [System.Drawing.Brushes]::Gray, ($x0 + 60), (20 * $cell + 40))
    $i++
}
$i = 0
foreach ($name in $accNames) {
    Draw-Sprite $g (Get-Block "static let ${name}: \[String\] =") (40 + $i * 90) (20 * $cell + 90) 8
    $i++
}
$outfitOut = Join-Path (Split-Path $PreviewOut) "outfits.png"
$bmp.Save($outfitOut, [System.Drawing.Imaging.ImageFormat]::Png)
$g.Dispose(); $bmp.Dispose()

# App icon: 1024x1024, opaque black, happy dog centered.
$icon = New-Object System.Drawing.Bitmap 1024, 1024
$g = [System.Drawing.Graphics]::FromImage($icon)
$g.Clear([System.Drawing.Color]::Black)
Draw-Sprite $g $pets['happy'] 128 176 48
Draw-Sprite $g $acc['happy'] 792 24 24
$iconPath = Join-Path $Root "App/Assets.xcassets/AppIcon.appiconset/AppIcon.png"
$icon.Save($iconPath, [System.Drawing.Imaging.ImageFormat]::Png)
$g.Dispose(); $icon.Dispose()
"Wrote $PreviewOut and $iconPath"
