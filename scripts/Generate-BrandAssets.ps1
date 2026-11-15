# Resizes the original logo into native asset sizes without altering the artwork.
# Run from PowerShell on Windows after replacing assets/branding/logo.png.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$brandRoot = [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$brandSource = [System.Drawing.Bitmap]::new((Join-Path $brandRoot 'assets/branding/logo.png'))
$brandBackground = [System.Drawing.ColorTranslator]::FromHtml('#00102d')

function Write-BrandImage([string]$RelativePath, [int]$Width, [int]$Height, [double]$Fill, [bool]$Opaque) {
  $assetPath = Join-Path $brandRoot $RelativePath
  [void][System.IO.Directory]::CreateDirectory([System.IO.Path]::GetDirectoryName($assetPath))
  $pixelFormat = if ($Opaque) { [System.Drawing.Imaging.PixelFormat]::Format24bppRgb } else { [System.Drawing.Imaging.PixelFormat]::Format32bppArgb }
  $canvas = [System.Drawing.Bitmap]::new($Width, $Height, $pixelFormat)
  $graphics = [System.Drawing.Graphics]::FromImage($canvas)
  try {
    $graphics.Clear($(if ($Opaque) { $brandBackground } else { [System.Drawing.Color]::Transparent }))
    $graphics.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $graphics.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
    $ratio = [Math]::Min($Width * $Fill / $brandSource.Width, $Height * $Fill / $brandSource.Height)
    $drawWidth = [int][Math]::Round($brandSource.Width * $ratio)
    $drawHeight = [int][Math]::Round($brandSource.Height * $ratio)
    $graphics.DrawImage($brandSource, [int](($Width - $drawWidth) / 2), [int](($Height - $drawHeight) / 2), $drawWidth, $drawHeight)
    $canvas.Save($assetPath, [System.Drawing.Imaging.ImageFormat]::Png)
  } finally {
    $graphics.Dispose()
    $canvas.Dispose()
  }
}

try {
  $densitySizes = @{ mdpi = 48; hdpi = 72; xhdpi = 96; xxhdpi = 144; xxxhdpi = 192 }
  foreach ($density in $densitySizes.Keys) {
    $iconSize = $densitySizes[$density]
    # Keep the complete rectangular logo inside circular launcher masks.
    Write-BrandImage "android/app/src/main/res/mipmap-$density/ic_launcher.png" $iconSize $iconSize 0.64 $true
    $splashSize = [int]($iconSize / 48 * 160)
    Write-BrandImage "android/app/src/main/res/drawable-$density/nw_splash_logo.png" $splashSize $splashSize 0.9 $false
    # Android 12+: 288dp canvas, with all artwork inside the 192dp circle.
    $systemSplashSize = [int]($iconSize / 48 * 288)
    Write-BrandImage "android/app/src/main/res/drawable-$density/nw_system_splash_logo.png" $systemSplashSize $systemSplashSize 0.44 $false
  }
  # Fit the entire logo rectangle inside the adaptive icon's 66dp safe circle
  # on a 108dp canvas, including room for launcher motion effects.
  Write-BrandImage 'android/app/src/main/res/drawable-nodpi/ic_launcher_foreground.png' 432 432 0.42 $false
  $catalogPath = Join-Path $brandRoot 'ios/Runner/Assets.xcassets/AppIcon.appiconset/Contents.json'
  $catalog = Get-Content -LiteralPath $catalogPath -Raw | ConvertFrom-Json
  foreach ($icon in $catalog.images) {
    $size = [int]([double]($icon.size.Split('x')[0]) * [double]($icon.scale.TrimEnd('x')))
    Write-BrandImage "ios/Runner/Assets.xcassets/AppIcon.appiconset/$($icon.filename)" $size $size 0.8 $true
  }
  for ($scale = 1; $scale -le 3; $scale++) {
    $suffix = if ($scale -eq 1) { '' } else { "@${scale}x" }
    Write-BrandImage "ios/Runner/Assets.xcassets/LaunchImage.imageset/LaunchImage$suffix.png" (168 * $scale) (152 * $scale) 0.95 $false
  }
  Write-Output 'Generated Android legacy/adaptive icons, iOS icons, and launch images.'
} finally {
  $brandSource.Dispose()
}
