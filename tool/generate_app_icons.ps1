Add-Type -AssemblyName System.Drawing

$canvas = 1024
$mint = [System.Drawing.Color]::FromArgb(190, 255, 120)
$teal = [System.Drawing.Color]::FromArgb(77, 222, 183)
$background = [System.Drawing.Color]::FromArgb(11, 25, 22)

function New-SparkPath {
  $path = [System.Drawing.Drawing2D.GraphicsPath]::new()
  $path.StartFigure()
  $path.AddBezier([single]512,[single]132,[single]554,[single]350,[single]674,[single]470,[single]892,[single]512)
  $path.AddBezier([single]892,[single]512,[single]674,[single]554,[single]554,[single]674,[single]512,[single]892)
  $path.AddBezier([single]512,[single]892,[single]470,[single]674,[single]350,[single]554,[single]132,[single]512)
  $path.AddBezier([single]132,[single]512,[single]350,[single]470,[single]470,[single]350,[single]512,[single]132)
  $path.CloseFigure()
  return $path
}

function New-Icon([int]$size, [int]$mode) {
  $bitmap = [System.Drawing.Bitmap]::new($size,$size,[System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
  $bitmap.SetResolution(96,96)
  $g = [System.Drawing.Graphics]::FromImage($bitmap)
  try {
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
    $g.Clear([System.Drawing.Color]::Transparent)
    $g.ScaleTransform([single]($size / [double]$canvas),[single]($size / [double]$canvas))

    if ($mode -eq 0) {
      $bg = [System.Drawing.Drawing2D.LinearGradientBrush]::new(
        [System.Drawing.Rectangle]::new(0,0,$canvas,$canvas),
        [System.Drawing.Color]::FromArgb(18,39,33),$background,[single]45)
      try { $g.FillRectangle($bg,0,0,$canvas,$canvas) } finally { $bg.Dispose() }
      $ring = [System.Drawing.Pen]::new([System.Drawing.Color]::FromArgb(75,117,88),[single]20)
      try { $g.DrawEllipse($ring,104,104,816,816) } finally { $ring.Dispose() }
    }

    $spark = New-SparkPath
    try {
      if ($mode -eq 0) {
        $shadow = $spark.Clone()
        $matrix = [System.Drawing.Drawing2D.Matrix]::new()
        $matrix.Translate(0,10)
        $shadow.Transform($matrix)
        $shadowFill = [System.Drawing.SolidBrush]::new([System.Drawing.Color]::FromArgb(90,4,30,25))
        try { $g.FillPath($shadowFill,$shadow) } finally { $shadowFill.Dispose(); $matrix.Dispose(); $shadow.Dispose() }
        $fill = [System.Drawing.Drawing2D.LinearGradientBrush]::new(
          [System.Drawing.Rectangle]::new(132,132,760,760),$mint,$teal,[single]42)
      } elseif ($mode -eq 2) {
        $fill = [System.Drawing.SolidBrush]::new([System.Drawing.Color]::White)
      } else {
        $fill = [System.Drawing.SolidBrush]::new($mint)
      }
      try { $g.FillPath($fill,$spark) } finally { $fill.Dispose() }
    } finally { $spark.Dispose() }

    foreach ($node in @(@(775,249,53),@(249,775,32))) {
      $x=[single]$node[0]; $y=[single]$node[1]; $radius=[single]$node[2]
      $edgeColor=if($mode -eq 2){[System.Drawing.Color]::White}else{[System.Drawing.Color]::FromArgb(25,56,46)}
      $edge=[System.Drawing.SolidBrush]::new($edgeColor)
      try { $g.FillEllipse($edge,$x-$radius-5,$y-$radius-5,($radius+5)*2,($radius+5)*2) } finally { $edge.Dispose() }
      $color=if($mode -eq 2){[System.Drawing.Color]::White}else{$mint}
      $dot=[System.Drawing.SolidBrush]::new($color)
      try { $g.FillEllipse($dot,$x-$radius,$y-$radius,$radius*2,$radius*2) } finally { $dot.Dispose() }
    }
  } finally { $g.Dispose() }
  return $bitmap
}

function Save-Png($source,[string]$path,[int]$size) {
  $target=[System.Drawing.Bitmap]::new($size,$size,[System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
  $g=[System.Drawing.Graphics]::FromImage($target)
  try {
    $g.Clear([System.Drawing.Color]::Transparent)
    $g.SmoothingMode=[System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $g.InterpolationMode=[System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $g.PixelOffsetMode=[System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
    $g.DrawImage($source,[System.Drawing.Rectangle]::new(0,0,$size,$size),0,0,$canvas,$canvas,[System.Drawing.GraphicsUnit]::Pixel)
    $target.Save($path,[System.Drawing.Imaging.ImageFormat]::Png)
  } finally { $g.Dispose(); $target.Dispose() }
}

function Save-Ico($source,[string]$path) {
  $sizes=@(16,24,32,48,64,128,256)
  $frames=[System.Collections.Generic.List[byte[]]]::new()
  foreach($size in $sizes) {
    $target=[System.Drawing.Bitmap]::new($size,$size,[System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g=[System.Drawing.Graphics]::FromImage($target)
    $memory=[System.IO.MemoryStream]::new()
    try {
      $g.SmoothingMode=[System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
      $g.InterpolationMode=[System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
      $g.PixelOffsetMode=[System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
      $g.DrawImage($source,[System.Drawing.Rectangle]::new(0,0,$size,$size),0,0,$canvas,$canvas,[System.Drawing.GraphicsUnit]::Pixel)
      $target.Save($memory,[System.Drawing.Imaging.ImageFormat]::Png)
      $frames.Add($memory.ToArray())
    } finally { $memory.Dispose(); $g.Dispose(); $target.Dispose() }
  }
  $stream=[System.IO.File]::Open($path,[System.IO.FileMode]::Create)
  $writer=[System.IO.BinaryWriter]::new($stream)
  try {
    $writer.Write([uint16]0); $writer.Write([uint16]1); $writer.Write([uint16]$sizes.Count)
    $offset=6+16*$sizes.Count
    for($i=0;$i -lt $sizes.Count;$i++) {
      $edge=if($sizes[$i] -eq 256){0}else{$sizes[$i]}
      $writer.Write([byte]$edge); $writer.Write([byte]$edge); $writer.Write([byte]0); $writer.Write([byte]0)
      $writer.Write([uint16]1); $writer.Write([uint16]32); $writer.Write([uint32]$frames[$i].Length); $writer.Write([uint32]$offset)
      $offset+=$frames[$i].Length
    }
    foreach($frame in $frames){$writer.Write($frame)}
  } finally {$writer.Dispose();$stream.Dispose()}
}

$root=(Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$brand=Join-Path $root 'assets\branding'
$full=New-Icon 1024 0
$foreground=New-Icon 1024 1
$monochrome=New-Icon 1024 2
try {
  Save-Png $full (Join-Path $brand 'app_icon.png') 1024
  Save-Png $foreground (Join-Path $brand 'app_icon_foreground.png') 1024
  Save-Png $monochrome (Join-Path $brand 'app_icon_monochrome.png') 1024

  $mac=Join-Path $root 'macos\Runner\Assets.xcassets\AppIcon.appiconset'
  foreach($size in @(16,32,64,128,256,512,1024)){Save-Png $full (Join-Path $mac "app_icon_$size.png") $size}

  $ios=Join-Path $root 'ios\Runner\Assets.xcassets\AppIcon.appiconset'
  $manifest=Get-Content (Join-Path $ios 'Contents.json') -Raw | ConvertFrom-Json
  foreach($entry in $manifest.images) {
    $points=[double](($entry.size -split 'x')[0]); $scale=[double]($entry.scale.TrimEnd('x'))
    Save-Png $full (Join-Path $ios $entry.filename) ([int][Math]::Round($points*$scale))
  }

  $android=Join-Path $root 'android\app\src\main\res'
  $densities=@('mdpi','hdpi','xhdpi','xxhdpi','xxxhdpi'); $launcherSizes=@(48,72,96,144,192); $adaptiveSizes=@(108,162,216,324,432)
  for($i=0;$i -lt $densities.Count;$i++) {
    $mipmap=Join-Path $android "mipmap-$($densities[$i])"; $drawable=Join-Path $android "drawable-$($densities[$i])"
    Save-Png $full (Join-Path $mipmap 'ic_launcher.png') $launcherSizes[$i]
    Save-Png $foreground (Join-Path $drawable 'ic_launcher_foreground.png') $adaptiveSizes[$i]
    Save-Png $monochrome (Join-Path $drawable 'ic_launcher_monochrome.png') $adaptiveSizes[$i]
  }

  Save-Ico $full (Join-Path $root 'windows\runner\resources\app_icon.ico')
  Save-Ico $full (Join-Path $brand 'tray_icon.ico')
} finally {$full.Dispose();$foreground.Dispose();$monochrome.Dispose()}
