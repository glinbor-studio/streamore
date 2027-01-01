# Generates the MSIX tile/logo assets and the Windows .ico from the brand
# icon.
Add-Type -AssemblyName System.Drawing

$ErrorActionPreference = 'Stop'
$root = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$source = Join-Path $root 'assets\brand\icon-1024.png'
$outDir = Join-Path $PSScriptRoot 'Assets'

if (-not (Test-Path $source)) { throw "Brand icon not found: $source" }
New-Item -ItemType Directory -Force -Path $outDir | Out-Null

$image = [System.Drawing.Image]::FromFile($source)

function Save-Square {
  param([int]$Size, [string]$Name)
  $bitmap = New-Object System.Drawing.Bitmap($Size, $Size)
  $graphics = [System.Drawing.Graphics]::FromImage($bitmap)
  $graphics.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
  $graphics.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
  $graphics.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
  $graphics.Clear([System.Drawing.Color]::Transparent)
  $graphics.DrawImage($image, 0, 0, $Size, $Size)
  $graphics.Dispose()
  $bitmap.Save((Join-Path $outDir $Name), [System.Drawing.Imaging.ImageFormat]::Png)
  $bitmap.Dispose()
}

function Save-Wide {
  param([int]$Width, [int]$Height, [int]$IconSize, [string]$Name)
  $bitmap = New-Object System.Drawing.Bitmap($Width, $Height)
  $graphics = [System.Drawing.Graphics]::FromImage($bitmap)
  $graphics.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
  $graphics.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
  $graphics.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
  # AppColors.background.
  $graphics.Clear([System.Drawing.Color]::FromArgb(255, 10, 10, 11))
  $x = [int](($Width - $IconSize) / 2)
  $y = [int](($Height - $IconSize) / 2)
  $graphics.DrawImage($image, $x, $y, $IconSize, $IconSize)
  $graphics.Dispose()
  $bitmap.Save((Join-Path $outDir $Name), [System.Drawing.Imaging.ImageFormat]::Png)
  $bitmap.Dispose()
}

function Save-Ico {
  # One PNG per size, as Windows picks the closest size for the taskbar,
  # the title bar and Explorer instead of shrinking the largest one.
  param([int[]]$Sizes, [string]$Path)
  $images = foreach ($size in $Sizes) {
    $bitmap = New-Object System.Drawing.Bitmap($size, $size)
    $graphics = [System.Drawing.Graphics]::FromImage($bitmap)
    $graphics.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $graphics.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
    $graphics.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
    $graphics.Clear([System.Drawing.Color]::Transparent)
    $graphics.DrawImage($image, 0, 0, $size, $size)
    $graphics.Dispose()
    $stream = New-Object System.IO.MemoryStream
    $bitmap.Save($stream, [System.Drawing.Imaging.ImageFormat]::Png)
    $bitmap.Dispose()
    , @($size, $stream.ToArray())
  }
  $out = New-Object System.IO.MemoryStream
  $writer = New-Object System.IO.BinaryWriter($out)
  $writer.Write([uint16]0)
  $writer.Write([uint16]1)
  $writer.Write([uint16]$images.Count)
  $offset = 6 + 16 * $images.Count
  foreach ($entry in $images) {
    $size = $entry[0]; $png = $entry[1]
    $side = if ($size -ge 256) { 0 } else { $size }
    $writer.Write([byte]$side)
    $writer.Write([byte]$side)
    $writer.Write([byte]0)
    $writer.Write([byte]0)
    $writer.Write([uint16]1)
    $writer.Write([uint16]32)
    $writer.Write([uint32]$png.Length)
    $writer.Write([uint32]$offset)
    $offset += $png.Length
  }
  foreach ($entry in $images) { $writer.Write([byte[]]$entry[1]) }
  $writer.Flush()
  [System.IO.File]::WriteAllBytes($Path, $out.ToArray())
  $writer.Dispose()
}

Save-Square -Size 50 -Name 'StoreLogo.png'
Save-Square -Size 44 -Name 'Square44x44Logo.png'
Save-Square -Size 150 -Name 'Square150x150Logo.png'
Save-Square -Size 310 -Name 'Square310x310Logo.png'
Save-Wide -Width 310 -Height 150 -IconSize 110 -Name 'Wide310x150Logo.png'
Save-Wide -Width 620 -Height 300 -IconSize 180 -Name 'SplashScreen.png'

# Taskbar, title bar, Start and Alt+Tab. Without the unplated variants
# Windows draws the 44 px logo on a coloured plate in the taskbar.
foreach ($size in 16, 24, 32, 48, 256) {
  Save-Square -Size $size -Name "Square44x44Logo.targetsize-$size.png"
  Save-Square -Size $size -Name "Square44x44Logo.targetsize-${size}_altform-unplated.png"
}

Save-Ico -Sizes 16, 20, 24, 32, 40, 48, 64, 256 `
  -Path (Join-Path $root 'windows\runner\resources\app_icon.ico')

$image.Dispose()
Get-ChildItem $outDir -Filter *.png | Select-Object Name, Length | Format-Table -AutoSize
