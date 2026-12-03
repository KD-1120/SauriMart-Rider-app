Add-Type -AssemblyName System.Drawing
$root = (Get-Location).Path
$source = [System.Drawing.Bitmap]::new((Join-Path $root 'assets/brand/Bold Orange S-Arrow Speed Logo.png'))
function Save-Resized($image, $size, $path, $transparent = $false) {
  $format = if ($transparent) { [System.Drawing.Imaging.PixelFormat]::Format32bppArgb } else { [System.Drawing.Imaging.PixelFormat]::Format24bppRgb }
  $out = [System.Drawing.Bitmap]::new($size, $size, $format)
  $graphics = [System.Drawing.Graphics]::FromImage($out)
  $graphics.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
  $graphics.DrawImage($image, 0, 0, $size, $size)
  $graphics.Dispose()
  $out.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
  $out.Dispose()
}
$iconDir = Join-Path $root 'ios/Runner/Assets.xcassets/AppIcon.appiconset'
$catalog = Get-Content (Join-Path $iconDir 'Contents.json') -Raw | ConvertFrom-Json
foreach ($entry in $catalog.images) {
  $size = [int]([double]($entry.size.Split('x')[0]) * [int]($entry.scale.Substring(0, 1)))
  Save-Resized $source $size (Join-Path $iconDir $entry.filename)
}
$densities = @{mdpi=48; hdpi=72; xhdpi=96; xxhdpi=144; xxxhdpi=192}
foreach ($density in $densities.Keys) {
  Save-Resized $source $densities[$density] (Join-Path $root "android/app/src/main/res/mipmap-$density/ic_launcher.png")
}
# Extract the logo mark and speed lines, excluding the decorative bottom wave.
$mask = [System.Drawing.Bitmap]::new(900, 900, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
for ($y = 210; $y -lt 890; $y++) {
  for ($x = 140; $x -lt 1040; $x++) {
    $pixel = $source.GetPixel($x, $y)
    $alpha = [Math]::Min(255, [Math]::Max(0, ([Math]::Max($pixel.R, [Math]::Max($pixel.G, $pixel.B)) - 35) * 3))
    if ($alpha -gt 0) { $mask.SetPixel($x - 140, $y - 100, [System.Drawing.Color]::FromArgb($alpha, 255, 255, 255)) }
  }
}
$notificationSizes = @{mdpi=24; hdpi=36; xhdpi=48; xxhdpi=72; xxxhdpi=96}
foreach ($density in $notificationSizes.Keys) {
  $dir = Join-Path $root "android/app/src/main/res/drawable-$density"
  New-Item -ItemType Directory -Force -Path $dir | Out-Null
  Save-Resized $mask $notificationSizes[$density] (Join-Path $dir 'ic_stat_sauri.png') $true
}
$source.Dispose()
$mask.Dispose()
