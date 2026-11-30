# Pace Orb: the five looks, their scenes inside the orb, their weather and the time-of-day tint.
# Dot-sourced by pace-orb.ps1. ASCII only.
#
# A look is one hashtable: body gradient, brushes, font, ring dash, palette, text offset and a
# scene scriptblock that fills $ui.Scene from $ctx (fill = fullest chat, stage = garden stage,
# animate, weather = good|warn|serious|usedup|idle, night). Adding a look = adding one entry.

$Looks = @{
  glass = @{ pal = $Dark; body = @('#343B48', '#121620'); centre = @(0.35, 0.3, 0.8); text = '#F5F7FA'; sub = '#B8C0CC'
             track = @('#FFFFFF', 0.18); tick = @('#FFFFFF', 0.9); edge = @('#FFFFFF', 0.25); font = 'Segoe UI'; dash = $false; dy = 0; light = $false; backing = $false
             halo = $null; particle = '#FFFFFF'; scene = $null }
  snow  = @{ pal = $Dark; body = @('#26406E', '#0A1126'); centre = @(0.5, 0.25, 0.9); text = '#F5F7FA'; sub = '#C6D2E6'
             track = @('#FFFFFF', 0.2); tick = @('#FFFFFF', 0.9); edge = @('#FFFFFF', 0.25); font = 'Segoe UI'; dash = $false; dy = 0; light = $false; backing = $true
             halo = '#9CC3FF'; particle = '#FFFFFF'
             scene = {
               param($ctx)
               Set-Seed 7
               $n = [int][Math]::Round(6 + 34 * $ctx.fill)
               $w = Get-SnowWind $ctx.weather
               $white = Get-Brush '#FFFFFF'
               for ($i = 0; $i -lt $n; $i++) {
                 $a = (Rnd) * 6.283; $d = [Math]::Sqrt((Rnd)) * 30
                 $x = $CX + $d * [Math]::Cos($a); $y = $CY + $d * [Math]::Sin($a)
                 $fl = New-Circle $x $y (0.5 + (Rnd) * 0.8) $white
                 $fl.Opacity = 0.45 + (Rnd) * 0.5
                 [void]$ui.Scene.Children.Add($fl)
                 $dur = (5 + 6 * (Rnd)) / $w.speed
                 $begin = (Rnd) * $dur
                 $swayT = 1.5 + (Rnd) * 2
                 if ($ctx.animate -and -not $w.still) {
                   $tt = [Windows.Media.TranslateTransform]::new(); $fl.RenderTransform = $tt
                   $dy = 68.0
                   $fall = New-Anim (-($y - ($CY - 34))) (($CY + 34) - $y) $dur -Forever -begin $begin
                   $tt.BeginAnimation([Windows.Media.TranslateTransform]::YProperty, $fall)
                   if ($w.slant -gt 0) {
                     $dx = -$dy * [Math]::Tan($w.slant * [Math]::PI / 180)
                     $tt.BeginAnimation([Windows.Media.TranslateTransform]::XProperty, (New-Anim (-$dx * ($y - ($CY - 34)) / $dy) ($dx * (($CY + 34) - $y) / $dy) $dur -Forever -begin $begin))
                   } else {
                     $tt.BeginAnimation([Windows.Media.TranslateTransform]::XProperty, (New-Anim -1.2 1.2 $swayT -Reverse -Forever))
                   }
                 }
               }
               $h = 4 + 14 * $ctx.fill
               if ($ctx.melt) { $h = 4 }
               $drift = New-PathShape ([string]::Format($Inv, 'M 14,{0} L 14,{1} Q 30,{2} 46,{3} T 82,{4} L 82,{0} Z', ($CY + 34), ($CY + 32 - $h), ($CY + 26 - $h), ($CY + 31 - $h), ($CY + 30 - $h))) (Get-Brush '#E8F0FA' 0.92)
               [void]$ui.Scene.Children.Add($drift)
               $pines = New-PathShape ([string]::Format($Inv, 'M 24,{0} l 4,-9 l 4,9 z M 66,{1} l 3.5,-8 l 3.5,8 z', ($CY + 31 - $h), ($CY + 30 - $h))) (Get-Brush '#0F2B2A')
               [void]$ui.Scene.Children.Add($pines)
             } }
  sky   = @{ pal = $Dark; body = @('#1A1C4A', '#05060F'); centre = @(0.5, 0.4, 0.8); text = '#F5F7FA'; sub = '#B9BEE0'
             track = @('#C8CDFF', 0.2); tick = @('#FFFFFF', 0.9); edge = @('#FFFFFF', 0.25); font = 'Segoe UI'; dash = $false; dy = 0; light = $false; backing = $true
             halo = '#46E6A0'; particle = '#FFFFFF'
             scene = {
               param($ctx)
               Set-Seed 21
               $stars = @()
               for ($i = 0; $i -lt 16; $i++) { $a = (Rnd) * 6.283; $d = 8 + [Math]::Sqrt((Rnd)) * 22; $stars += , @(($CX + $d * [Math]::Cos($a)), ($CY + $d * [Math]::Sin($a)), (0.5 + (Rnd) * 0.8)) }
               $pts = (@(2, 5, 9, 11) | ForEach-Object { '{0},{1}' -f (F $stars[$_][0]), (F $stars[$_][1]) }) -join ' L '
               [void]$ui.Scene.Children.Add((New-PathShape ('M ' + $pts) $null (Get-Brush '#AAB2FF' 0.45) 0.5))
               $white = Get-Brush '#FFFFFF'
               for ($i = 0; $i -lt $stars.Count; $i++) {
                 $s = New-Circle $stars[$i][0] $stars[$i][1] $stars[$i][2] $white
                 $s.Opacity = 0.8
                 [void]$ui.Scene.Children.Add($s)
                 if ($ctx.animate -and ($i % 3) -eq 0) { $s.BeginAnimation([Windows.UIElement]::OpacityProperty, (New-Anim 0.25 0.95 (1.4 + ($i % 5) * 0.4) -Reverse -Forever -begin ($i * 0.13))) }
               }
               if ($ctx.daySky) { Add-Moon }
               $ui.Scene.Opacity = if ($ctx.weather -eq 'warn') { 0.7 } else { 1.0 }
             } }
  garden = @{ pal = $Light; body = @('#FBF6E6', '#E4DAC0'); centre = @(0.4, 0.3, 0.85); text = '#2B2A26'; sub = '#5E5A4E'
             track = @('#2B2A26', 0.14); tick = @('#2B2A26', 0.85); edge = @('#2B2A26', 0.35); font = 'Segoe UI'; dash = $false; dy = -4; light = $true; backing = $false
             halo = $null; particle = '#D9778F'
             scene = {
               param($ctx)
               [void]$ui.Scene.Children.Add((New-PathShape ([string]::Format($Inv, 'M 30,{0} Q 48,{1} 66,{0} L 66,{2} L 30,{2} Z', ($CY + 26), ($CY + 21), ($CY + 34))) (Get-Brush '#B9A97F' 0.55)))
               $plant = [Windows.Controls.Canvas]::new()
               $stemB = Get-Brush '#3E7A3A'; $leafB = Get-Brush '#5FA052'
               $st = [int]$ctx.stage
               if ($st -eq 0) {
                 [void]$plant.Children.Add((New-Circle 48 ($CY + 23.5) 1.6 (Get-Brush '#7A5A36')))
               } else {
                 $top = switch ($st) { 1 { $CY + 14 } 2 { $CY + 11 } 3 { $CY + 10 } default { $CY + 12 } }
                 [void]$plant.Children.Add((New-PathShape ([string]::Format($Inv, 'M 48,{0} C 48,{1} 47,{2} 48,{3}', ($CY + 24), ($CY + 20), ($CY + 17), $top)) $null $stemB 1.3))
                 [void]$plant.Children.Add((New-PathShape ([string]::Format($Inv, 'M 48,{0} c -4,-1 -6,-4 -6,-6 c 3,0 6,2 6,6 z M 48,{1} c 4,-1 6,-4 6,-6 c -3,0 -6,2 -6,6 z', ($CY + 19), ($CY + 17))) $leafB))
                 if ($st -ge 2) {
                   [void]$plant.Children.Add((New-PathShape ([string]::Format($Inv, 'M 48,{0} c -3,-0.5 -4.5,-2.5 -4.5,-4.5 c 2.5,0 4.5,1.5 4.5,4.5 z M 48,{1} c 3,-0.5 4.5,-2.5 4.5,-4.5 c -2.5,0 -4.5,1.5 -4.5,4.5 z', ($CY + 15.5), ($CY + 14))) $leafB))
                 }
                 if ($st -eq 3) { [void]$plant.Children.Add((New-Circle 48 ($CY + 9.5) 1.8 (Get-Brush '#C8506A'))) }
                 if ($st -ge 4) {
                   $petal = Get-Brush '#E07A9A'
                   for ($k = 0; $k -lt 5; $k++) { $a = $k * 2 * [Math]::PI / 5; [void]$plant.Children.Add((New-Circle (48 + 2.2 * [Math]::Sin($a)) ($top - 2.2 * [Math]::Cos($a)) 1.5 $petal)) }
                   [void]$plant.Children.Add((New-Circle 48 $top 1.1 (Get-Brush '#F2C14E')))
                 }
               }
               [void]$ui.Scene.Children.Add($plant)
               $rt = [Windows.Media.RotateTransform]::new(0, 48, ($CY + 24)); $plant.RenderTransform = $rt
               if ($ctx.weather -eq 'usedup') { $rt.Angle = 10 }                              # leaves droop
               elseif ($ctx.animate -and -not $ctx.night) {
                 $amp = if ($ctx.weather -eq 'warn') { 6 } else { 3 }                         # sway doubles in wind
                 $rt.BeginAnimation([Windows.Media.RotateTransform]::AngleProperty, (New-Anim (-$amp) $amp 3.2 -Reverse -Forever))
               }
               if ($ctx.night) {
                 # Fireflies come out and the plant sleeps.
                 Set-Seed 13
                 for ($k = 0; $k -lt 4; $k++) {
                   $ff = New-Circle (30 + (Rnd) * 36) (34 + (Rnd) * 26) 0.9 (Get-Brush '#F7E37A')
                   [void]$ui.Scene.Children.Add($ff)
                   if ($ctx.animate) { $ff.BeginAnimation([Windows.UIElement]::OpacityProperty, (New-Anim 0.1 1 (1.2 + $k * 0.35) -Reverse -Forever -begin ($k * 0.4))) }
                 }
               }
             } }
  terminal = @{ pal = $Dark; body = @('#0B140D', '#020402'); centre = @(0.5, 0.5, 0.7); text = '#39FF7A'; sub = '#22B455'
             track = @('#39FF7A', 0.16); tick = @('#C8FFD9', 1.0); edge = @('#39FF7A', 0.5); font = 'Consolas'; dash = $true; dy = 0; light = $false; backing = $true
             halo = '#39FF7A'; particle = '#39FF7A'
             scene = {
               param($ctx)
               $g = Get-Brush '#39FF7A' 0.07
               for ($y = $CY - 30; $y -lt $CY + 32; $y += 3) { [void]$ui.Scene.Children.Add((New-PathShape ([string]::Format($Inv, 'M 14,{0} L 82,{0}', $y)) $null $g 0.5)) }
               if ($ctx.animate) {
                 $bar = New-PathShape 'M 16,0 L 80,0' $null (Get-Brush '#39FF7A' 0.10) 3
                 $tt = [Windows.Media.TranslateTransform]::new(); $bar.RenderTransform = $tt
                 [void]$ui.Scene.Children.Add($bar)
                 $speed = if ($ctx.weather -eq 'warn') { 3.5 } else { 6 }
                 $tt.BeginAnimation([Windows.Media.TranslateTransform]::YProperty, (New-Anim ($CY - 34) ($CY + 34) $speed -Forever))
               }
             } }
}

function Get-SnowWind([string]$w) {
  switch ($w) {
    'warn'    { @{ slant = 12; speed = 1.4; still = $false } }
    'serious' { @{ slant = 25; speed = 1.8; still = $false } }
    'usedup'  { @{ slant = 0; speed = 1.0; still = $true } }
    default   { @{ slant = 0; speed = 1.0; still = $false } }
  }
}

$script:Look = $null
$script:SceneKey = ''
$script:WeatherKey = ''
$script:TintKey = ''
function Get-LookDef { $Looks[$state.look] }

function Set-Look {
  $L = Get-LookDef
  $g = [Windows.Media.RadialGradientBrush]::new()
  $g.GradientOrigin = [Windows.Point]::new($L.centre[0], $L.centre[1]); $g.Center = $g.GradientOrigin
  $g.RadiusX = $L.centre[2]; $g.RadiusY = $L.centre[2]
  [void]$g.GradientStops.Add([Windows.Media.GradientStop]::new([Windows.Media.ColorConverter]::ConvertFromString($L.body[0]), 0))
  [void]$g.GradientStops.Add([Windows.Media.GradientStop]::new([Windows.Media.ColorConverter]::ConvertFromString($L.body[1]), 1))
  $ui.Body.Fill = $g
  $ui.Body.Stroke = Get-Brush $L.edge[0] $L.edge[1]
  $ui.Track7.Stroke = Get-Brush $L.track[0] $L.track[1]; $ui.Track5.Stroke = $ui.Track7.Stroke
  $tick = Get-Brush $L.tick[0] $L.tick[1]
  $ui.TickSeven.Stroke = $tick; $ui.TickFive.Stroke = $tick
  foreach ($arc in @($ui.ArcSeven, $ui.ArcFive)) {
    $arc.BeginAnimation([Windows.Shapes.Shape]::StrokeDashOffsetProperty, $null)
    $arc.Tag = $null; $arc.StrokeDashOffset = 0
    if ($L.dash) {
      $arc.StrokeDashArray = [Windows.Media.DoubleCollection]::Parse('0.8 0.4')
      $arc.StrokeDashCap = 'Flat'; $arc.StrokeStartLineCap = 'Flat'; $arc.StrokeEndLineCap = 'Flat'
    } else {
      $arc.StrokeDashArray = $null; $arc.StrokeStartLineCap = 'Round'; $arc.StrokeEndLineCap = 'Round'
    }
  }
  $script:RingFill = @{ five = -1.0; seven = -1.0 }
  $ui.Big.Foreground = Get-Brush $L.text; $ui.Small.Foreground = Get-Brush $L.sub
  $ff = [Windows.Media.FontFamily]::new($L.font)
  $ui.Big.FontFamily = $ff; $ui.Small.FontFamily = $ff
  $ui.TextShift.Y = $L.dy
  $ui.TextBack.Visibility = if ($L.backing) { 'Visible' } else { 'Collapsed' }
  [Windows.Controls.Canvas]::SetTop($ui.TextBack, 34.5 + $L.dy)
  $ui.Body.Opacity = 1.0; $ui.Scene.Opacity = 1.0; $ui.Scene.RenderTransform = $null
  $script:Look = $state.look
  $script:SceneKey = ''; $script:WeatherKey = ''; $script:TintKey = ''
  $script:DotKey = ''
}

# A look change cross-fades over 300 ms: a snapshot of the old orb fades out on top.
function Start-LookFade {
  if (-not (Test-Feat 'transitions') -or -not (Test-Motion) -or $ui.Orb.ActualWidth -le 0) { return }
  try {
    $m = Get-Dpi
    $rtb = [Windows.Media.Imaging.RenderTargetBitmap]::new([int](96 * $m[0]), [int](96 * $m[1]), 96 * $m[0], 96 * $m[1], [Windows.Media.PixelFormats]::Pbgra32)
    $rtb.Render($ui.Orb)
    $ui.Fade.Source = $rtb
    $a = New-Anim 1 0 0.3; $a.FillBehavior = 'Stop'
    $ui.Fade.Opacity = 0
    $ui.Fade.BeginAnimation([Windows.UIElement]::OpacityProperty, $a)
  } catch {}
}

function Get-DayPeriod {
  $h = (Get-Date).Hour
  if ($h -ge 5 -and $h -lt 8) { 'dawn' } elseif ($h -ge 8 -and $h -lt 17) { 'day' } elseif ($h -ge 17 -and $h -lt 20) { 'dusk' } else { 'night' }
}

# Moon phase from the date: synodic month counted from the new moon of 2000-01-06 18:14 UTC.
function Get-MoonPhase([datetime]$utc) {
  $ref = [datetime]::new(2000, 1, 6, 18, 14, 0, [DateTimeKind]::Utc)
  $age = (($utc - $ref).TotalDays % 29.530588853 + 29.530588853) % 29.530588853
  $age / 29.530588853
}
function Add-Moon {
  $p = Get-MoonPhase ([datetime]::UtcNow)
  $mx = 63.0; $my = 30.0; $r = 4.0
  $moon = [Windows.Controls.Canvas]::new()
  $moon.Clip = [Windows.Media.EllipseGeometry]::new([Windows.Point]::new($mx, $my), $r, $r)
  [void]$moon.Children.Add((New-Circle $mx $my $r (Get-Brush '#F2F0E6')))
  # The shadow slides off to the left while waxing and back in from the right while waning.
  $off = if ($p -lt 0.5) { -2 * $r * ($p * 2) } else { 2 * $r * (2 - 2 * $p) }
  [void]$moon.Children.Add((New-Circle ($mx + $off) $my ($r + 0.2) (Get-Brush '#141640')))
  [void]$ui.Scene.Children.Add($moon)
  [void]$ui.Scene.Children.Add((New-Circle $mx $my ($r + 1.6) (Get-Brush '#F2F0E6' 0.08)))
}

function Update-Scene([double]$fill, [int]$stage, [string]$weather) {
  $L = Get-LookDef
  $anim = Test-Motion
  $night = (Test-On 'daySky') -and (Get-DayPeriod) -eq 'night'
  $wx = if (Test-On 'weather') { $weather } else { 'none' }
  $key = switch ($state.look) {
    'snow'   { '{0}|{1}|{2}|{3}' -f $state.look, [int][Math]::Round($fill * 17), $anim, $wx }
    'garden' { '{0}|{1}|{2}|{3}|{4}' -f $state.look, $stage, $anim, $night, $wx }
    'sky'    { '{0}|{1}|{2}|{3}|{4}' -f $state.look, $anim, $wx, (Test-On 'daySky'), [int]((Get-MoonPhase ([datetime]::UtcNow)) * 30) }
    default  { '{0}|{1}|{2}' -f $state.look, $anim, $wx }
  }
  if (-not $win.IsVisible -and -not $script:SelfTesting) { $key = 'hidden' }
  if ($key -eq $script:SceneKey) { return }
  $script:SceneKey = $key
  $ui.Scene.Children.Clear(); $ui.Scene.Opacity = 1.0
  if ($key -eq 'hidden' -or -not $L.scene) { return }
  & $L.scene @{ fill = $fill; stage = $stage; animate = $anim; weather = $wx; night = $night; daySky = (Test-On 'daySky'); melt = $false }
}

# Weather inside the orb (spec 17.3). Plan-limit pressure only; never context.
function Update-WeatherInside([string]$weather, [bool]$underPace) {
  $L = Get-LookDef
  $on = Test-On 'weather'
  $anim = Test-Motion
  $key = '{0}|{1}|{2}|{3}|{4}' -f $state.look, $on, $weather, $underPace, $anim
  if (-not $win.IsVisible -and -not $script:SelfTesting) { $key = 'hidden' }
  if ($key -eq $script:WeatherKey) { return }
  $script:WeatherKey = $key
  $c = $ui.Weather
  $c.Children.Clear(); $c.BeginAnimation([Windows.UIElement]::OpacityProperty, $null); $c.Opacity = 1
  $c.RenderTransform = $null
  $ui.Body.Opacity = 1.0
  $ui.Body.Stroke = Get-Brush $L.edge[0] $L.edge[1]
  if (-not $on -or $key -eq 'hidden') { return }
  switch ($state.look) {
    'glass' {
      if ($weather -eq 'warn' -or $weather -eq 'serious') { $ui.Body.Stroke = Get-Brush $Dark.warn 0.6 }
      if ($weather -eq 'usedup') { $ui.Body.Opacity = 0.85 }
    }
    'snow' {
      if ($weather -eq 'usedup') {
        [void]$c.Children.Add((New-Circle $CX $CY 30.5 $null (Get-Brush '#DDEBFF' 0.55) 1.6))
        Set-Seed 3
        for ($k = 0; $k -lt 10; $k++) { $p1 = Get-Pt 30.5 ($k / 10); $p2 = Get-Pt 27 ($k / 10 + 0.01); [void]$c.Children.Add((New-PathShape ([string]::Format($Inv, 'M {0},{1} L {2},{3}', $p1[0], $p1[1], $p2[0], $p2[1])) $null (Get-Brush '#EAF3FF' 0.7) 0.8)) }
      }
    }
    'sky' {
      if ($weather -eq 'good' -and $underPace) {
        $a1 = New-PathShape 'M 14,40 Q 30,26 48,36 T 82,30 L 82,48 Q 62,42 48,52 T 14,56 Z' (Get-Brush '#46E6A0' 0.28)
        $a2 = New-PathShape 'M 14,48 Q 34,36 50,46 T 82,40 L 82,54 Q 60,50 48,60 T 14,62 Z' (Get-Brush '#9B7BFF' 0.22)
        [void]$c.Children.Add($a1); [void]$c.Children.Add($a2)
        if ($anim) { $a1.BeginAnimation([Windows.UIElement]::OpacityProperty, (New-Anim 0.5 1 4 -Reverse -Forever)); $a2.BeginAnimation([Windows.UIElement]::OpacityProperty, (New-Anim 1 0.45 5 -Reverse -Forever)) }
      } elseif ($weather -eq 'warn') {
        $veil = New-PathShape 'M 10,30 Q 30,22 50,28 T 90,26 L 90,44 Q 64,38 48,44 T 10,46 Z' (Get-Brush '#9AA4C8' 0.22)
        [void]$c.Children.Add($veil)
        if ($anim) { $tt = [Windows.Media.TranslateTransform]::new(); $veil.RenderTransform = $tt; $tt.BeginAnimation([Windows.Media.TranslateTransform]::XProperty, (New-Anim -6 6 9 -Reverse -Forever)) }
      } elseif ($weather -eq 'serious') {
        $m = New-PathShape 'M 26,24 L 40,32' $null (Get-Brush '#FFFFFF' 0.9) 1.2
        [void]$c.Children.Add($m)
        if ($anim) {
          $tt = [Windows.Media.TranslateTransform]::new(); $m.RenderTransform = $tt
          $kx = [Windows.Media.Animation.DoubleAnimationUsingKeyFrames]::new(); $kx.Duration = [Windows.Duration]::new([TimeSpan]::FromSeconds(3)); $kx.RepeatBehavior = [Windows.Media.Animation.RepeatBehavior]::Forever
          [void]$kx.KeyFrames.Add([Windows.Media.Animation.LinearDoubleKeyFrame]::new(0, [Windows.Media.Animation.KeyTime]::FromTimeSpan([TimeSpan]::Zero)))
          [void]$kx.KeyFrames.Add([Windows.Media.Animation.LinearDoubleKeyFrame]::new(30, [Windows.Media.Animation.KeyTime]::FromTimeSpan([TimeSpan]::FromSeconds(0.7))))
          [void]$kx.KeyFrames.Add([Windows.Media.Animation.DiscreteDoubleKeyFrame]::new(30, [Windows.Media.Animation.KeyTime]::FromTimeSpan([TimeSpan]::FromSeconds(3))))
          $ky = $kx.Clone(); $ky.KeyFrames[1].Value = 17; $ky.KeyFrames[2].Value = 17
          $ko = [Windows.Media.Animation.DoubleAnimationUsingKeyFrames]::new(); $ko.Duration = $kx.Duration; $ko.RepeatBehavior = [Windows.Media.Animation.RepeatBehavior]::Forever
          [void]$ko.KeyFrames.Add([Windows.Media.Animation.LinearDoubleKeyFrame]::new(1, [Windows.Media.Animation.KeyTime]::FromTimeSpan([TimeSpan]::Zero)))
          [void]$ko.KeyFrames.Add([Windows.Media.Animation.LinearDoubleKeyFrame]::new(0, [Windows.Media.Animation.KeyTime]::FromTimeSpan([TimeSpan]::FromSeconds(0.7))))
          [void]$ko.KeyFrames.Add([Windows.Media.Animation.DiscreteDoubleKeyFrame]::new(0, [Windows.Media.Animation.KeyTime]::FromTimeSpan([TimeSpan]::FromSeconds(3))))
          foreach ($k in @($kx, $ky, $ko)) { [Windows.Media.Animation.Timeline]::SetDesiredFrameRate($k, $script:FrameRate) }
          $tt.BeginAnimation([Windows.Media.TranslateTransform]::XProperty, $kx)
          $tt.BeginAnimation([Windows.Media.TranslateTransform]::YProperty, $ky)
          $m.BeginAnimation([Windows.UIElement]::OpacityProperty, $ko)
        }
      } elseif ($weather -eq 'usedup') {
        $ec = New-Circle $CX ($CY + $L.dy) 13.5 (Get-Brush '#000000' 0.85) (Get-Brush '#FFE7B0' 0.8) 1.2
        [void]$c.Children.Add($ec)
        if ($anim) { $tt = [Windows.Media.TranslateTransform]::new(); $ec.RenderTransform = $tt; $tt.BeginAnimation([Windows.Media.TranslateTransform]::XProperty, (New-Anim -2 2 6 -Reverse -Forever)) }
      }
    }
    'garden' {
      if ($weather -eq 'good') {
        $rays = [Windows.Controls.Canvas]::new()
        for ($k = 0; $k -lt 5; $k++) { $a = 0.30 + $k * 0.07; [void]$rays.Children.Add((New-PathShape ([string]::Format($Inv, 'M 18,18 L {0},{1}', (18 + 40 * [Math]::Cos($a)), (18 + 40 * [Math]::Sin($a)))) $null (Get-Brush '#F2C14E' 0.35) 1.6)) }
        [void]$rays.Children.Add((New-Circle 20 20 5 (Get-Brush '#F7D774' 0.8)))
        [void]$c.Children.Add($rays)
        if ($anim) { $rays.BeginAnimation([Windows.UIElement]::OpacityProperty, (New-Anim 0.55 1 4 -Reverse -Forever)) }
      } elseif ($weather -eq 'warn') {
        foreach ($cl in @(@(30, 26, 0), @(58, 22, 1))) {
          $g = [Windows.Controls.Canvas]::new()
          [void]$g.Children.Add((New-Circle $cl[0] $cl[1] 4.5 (Get-Brush '#FFFFFF' 0.9))); [void]$g.Children.Add((New-Circle ($cl[0] + 5) ($cl[1] + 1) 3.6 (Get-Brush '#FFFFFF' 0.9))); [void]$g.Children.Add((New-Circle ($cl[0] - 5) ($cl[1] + 1.5) 3.2 (Get-Brush '#FFFFFF' 0.9)))
          [void]$c.Children.Add($g)
          if ($anim) { $tt = [Windows.Media.TranslateTransform]::new(); $g.RenderTransform = $tt; $tt.BeginAnimation([Windows.Media.TranslateTransform]::XProperty, (New-Anim -5 5 (7 + 2 * $cl[2]) -Reverse -Forever)) }
        }
      } elseif ($weather -eq 'serious') {
        $veil = [Windows.Shapes.Rectangle]::new(); $veil.Width = 68; $veil.Height = 68; $veil.Fill = Get-Brush '#5B6B80' 0.28
        [Windows.Controls.Canvas]::SetLeft($veil, 14); [Windows.Controls.Canvas]::SetTop($veil, 14)
        [void]$c.Children.Add($veil)
        Set-Seed 9
        for ($k = 0; $k -lt 16; $k++) {
          $x = 18 + (Rnd) * 60; $y = 18 + (Rnd) * 54
          $dr = New-PathShape ([string]::Format($Inv, 'M {0},{1} l -1.2,4', $x, $y)) $null (Get-Brush '#3E6FA8' 0.7) 0.9
          [void]$c.Children.Add($dr)
          if ($anim) { $tt = [Windows.Media.TranslateTransform]::new(); $dr.RenderTransform = $tt; $d = 0.7 + (Rnd) * 0.5; $tt.BeginAnimation([Windows.Media.TranslateTransform]::YProperty, (New-Anim (-$y + 14) (82 - $y) $d -Forever -begin ((Rnd) * $d))) }
        }
      } elseif ($weather -eq 'usedup') {
        $dusk = [Windows.Shapes.Rectangle]::new(); $dusk.Width = 68; $dusk.Height = 68; $dusk.Fill = Get-Brush '#C8642A' 0.2
        [Windows.Controls.Canvas]::SetLeft($dusk, 14); [Windows.Controls.Canvas]::SetTop($dusk, 14)
        [void]$c.Children.Add($dusk)
      }
    }
    'terminal' {
      if ($anim -and ($weather -eq 'warn' -or $weather -eq 'serious')) {
        # amber: scanline jitter every 8 s; coral: a 100 ms glitch flick every 4 s.
        $period = if ($weather -eq 'warn') { 8 } else { 4 }
        $tt = [Windows.Media.TranslateTransform]::new(); $ui.Scene.RenderTransform = $tt
        $kj = [Windows.Media.Animation.DoubleAnimationUsingKeyFrames]::new(); $kj.Duration = [Windows.Duration]::new([TimeSpan]::FromSeconds($period)); $kj.RepeatBehavior = [Windows.Media.Animation.RepeatBehavior]::Forever
        foreach ($kf in @(@(0, 0), @(1.5, 0.05), @(-1, 0.1), @(0, 0.15))) { [void]$kj.KeyFrames.Add([Windows.Media.Animation.DiscreteDoubleKeyFrame]::new($kf[0], [Windows.Media.Animation.KeyTime]::FromTimeSpan([TimeSpan]::FromSeconds($kf[1])))) }
        $tt.BeginAnimation([Windows.Media.TranslateTransform]::YProperty, $kj)
        if ($weather -eq 'serious') {
          $flick = [Windows.Shapes.Rectangle]::new(); $flick.Width = 68; $flick.Height = 68; $flick.Fill = Get-Brush '#39FF7A' 0.18
          [Windows.Controls.Canvas]::SetLeft($flick, 14); [Windows.Controls.Canvas]::SetTop($flick, 14)
          [void]$c.Children.Add($flick)
          $ko = [Windows.Media.Animation.DoubleAnimationUsingKeyFrames]::new(); $ko.Duration = $kj.Duration; $ko.RepeatBehavior = [Windows.Media.Animation.RepeatBehavior]::Forever
          foreach ($kf in @(@(0, 0), @(1, 0.02), @(0, 0.1))) { [void]$ko.KeyFrames.Add([Windows.Media.Animation.DiscreteDoubleKeyFrame]::new($kf[0], [Windows.Media.Animation.KeyTime]::FromTimeSpan([TimeSpan]::FromSeconds($kf[1])))) }
          $flick.BeginAnimation([Windows.UIElement]::OpacityProperty, $ko)
        }
      } else { $ui.Scene.RenderTransform = $null }
    }
  }
}

# The "at reset" weather beat, once per reset (spec 17.3 last column).
function Start-ResetBeat {
  if (-not (Test-Motion)) { return }
  $c = $ui.Fx
  switch ($state.look) {
    'sky' {
      for ($k = 0; $k -lt 6; $k++) {
        $m = New-PathShape ([string]::Format($Inv, 'M {0},{1} l 8,5', (20 + $k * 7), (18 + ($k % 3) * 6))) $null (Get-Brush '#FFFFFF' 0.9) 1
        $tt = [Windows.Media.TranslateTransform]::new(); $m.RenderTransform = $tt
        Add-Fx $m 2
        $b = $k * 0.25
        $tt.BeginAnimation([Windows.Media.TranslateTransform]::XProperty, (New-Anim 0 22 0.7 -begin $b))
        $tt.BeginAnimation([Windows.Media.TranslateTransform]::YProperty, (New-Anim 0 14 0.7 -begin $b))
        $m.Opacity = 0; $m.BeginAnimation([Windows.UIElement]::OpacityProperty, (New-Anim 1 0 0.7 -begin $b))
      }
    }
    'garden' {
      $sun = New-Circle $CX $CY 32 (Get-Brush '#FFC66E' 0.45)
      Add-Fx $sun 3
      $sun.BeginAnimation([Windows.UIElement]::OpacityProperty, (New-Anim 1 0 3))
    }
    default {
      # glass sheen, snow melt light, terminal boot sweep: one band across the body.
      $hex = switch ($state.look) { 'terminal' { '#39FF7A' } 'snow' { '#DDEBFF' } default { '#FFFFFF' } }
      $band = [Windows.Shapes.Rectangle]::new(); $band.Width = 68; $band.Height = 10
      $lg = [Windows.Media.LinearGradientBrush]::new(); $lg.StartPoint = [Windows.Point]::new(0, 0); $lg.EndPoint = [Windows.Point]::new(0, 1)
      [void]$lg.GradientStops.Add([Windows.Media.GradientStop]::new((Get-Color $hex 0), 0)); [void]$lg.GradientStops.Add([Windows.Media.GradientStop]::new((Get-Color $hex 0.55), 0.5)); [void]$lg.GradientStops.Add([Windows.Media.GradientStop]::new((Get-Color $hex 0), 1))
      $band.Fill = $lg
      $holder = [Windows.Controls.Canvas]::new(); $holder.Width = 96; $holder.Height = 96
      $holder.Clip = [Windows.Media.EllipseGeometry]::new([Windows.Point]::new(48, 48), 31.5, 31.5)
      [Windows.Controls.Canvas]::SetLeft($band, 14)
      [void]$holder.Children.Add($band)
      $tt = [Windows.Media.TranslateTransform]::new(); $band.RenderTransform = $tt
      Add-Fx $holder 1.4
      $tt.BeginAnimation([Windows.Media.TranslateTransform]::YProperty, (New-Anim 10 80 1.2 -Ease))
    }
  }
}

# Time of day tint (spec 17.10): glass, snow and garden bodies, changing over 60 s.
function Update-DayTint {
  $on = (Test-On 'daySky') -and @('glass', 'snow', 'garden') -contains $state.look
  $p = if ($on) { Get-DayPeriod } else { 'off' }
  $key = $state.look + '|' + $p
  if ($key -eq $script:TintKey) { return }
  $first = $script:TintKey -eq '' -or $script:TintKey.Split('|')[0] -ne $state.look
  $script:TintKey = $key
  $t = switch ($p) { 'dawn' { @('#FF8FA3', 0.08) } 'dusk' { @('#FFB347', 0.10) } 'night' { @('#3A5BFF', 0.12) } default { @('#000000', 0.0) } }
  $ui.Tint.Fill = Get-Brush $t[0]
  if ($first -or $script:SelfTesting -or -not (Test-Motion)) { $ui.Tint.BeginAnimation([Windows.UIElement]::OpacityProperty, $null); $ui.Tint.Opacity = $t[1] }
  else { $a = New-Anim $ui.Tint.Opacity $t[1] 60; $a.FillBehavior = 'HoldEnd'; $ui.Tint.BeginAnimation([Windows.UIElement]::OpacityProperty, $a) }
}
