# Pace Orb: effects. Layers around the orb (aura), on the screen edges and across the screen
# (moments, desktop weather); sounds; panel charts and the Switches tab; the reliability
# rules (governor, full-screen, battery); and the self-test.
# Dot-sourced by pace-orb.ps1. ASCII only.
#
# Every effect runs inside Invoke-Effect '<id>' so a failure switches off only that effect
# for this run (spec 18.2). Layer windows are click-through (WS_EX_TRANSPARENT) and exist
# only while a switch that needs them is on (spec 16).

$A = 144.0   # aura centre (aura box is 288 x 288 units)

# ---------- layer windows ----------
$script:Layers = @{}
function New-LayerWindow([string]$name, [double]$w, [double]$h) {
  $lw = [Windows.Window]::new()
  $lw.WindowStyle = 'None'; $lw.AllowsTransparency = $true; $lw.Background = [Windows.Media.Brushes]::Transparent
  $lw.Topmost = $true; $lw.ShowInTaskbar = $false; $lw.ShowActivated = $false; $lw.Focusable = $false
  $lw.ResizeMode = 'NoResize'; $lw.IsHitTestVisible = $false; $lw.Title = "Pace Orb $name"
  $lw.Width = $w; $lw.Height = $h
  $lw.Add_SourceInitialized({
    param($s, $e)
    $h2 = (New-Object Windows.Interop.WindowInteropHelper $s).Handle
    # WS_EX_LAYERED | WS_EX_TRANSPARENT | WS_EX_TOOLWINDOW | WS_EX_NOACTIVATE: never takes the mouse.
    $ex = [PaceOrb.Win]::GetWindowLong($h2, -20)
    [void][PaceOrb.Win]::SetWindowLong($h2, -20, ($ex -bor 0x80000 -bor 0x20 -bor 0x80 -bor 0x08000000))
    $s.Tag = $h2
  })
  $lw
}
function Get-LayerNames { @($script:Layers.Keys | Where-Object { $script:Layers[$_].win.IsVisible } | Sort-Object) }
function Close-Layer([string]$name) {
  $l = $script:Layers[$name]
  if ($l) { try { $l.win.Close() } catch {}; $script:Layers.Remove($name) }
}
function Close-Layers { foreach ($n in @($script:Layers.Keys)) { Close-Layer $n } }
function Get-WorkArea {
  $m = Get-Dpi
  $s = [double]$ui.Scale.ScaleX
  $cx = ((Get-OrbLeft) + 48 * $s) * $m[0]; $cy = ((Get-OrbTop) + 48 * $s) * $m[1]
  $scr = [System.Windows.Forms.Screen]::FromPoint([System.Drawing.Point]::new([int]$cx, [int]$cy))
  $w = $scr.WorkingArea
  @{ L = $w.Left / $m[0]; T = $w.Top / $m[1]; W = $w.Width / $m[0]; H = $w.Height / $m[1]; Key = '{0},{1},{2},{3}' -f $w.Left, $w.Top, $w.Width, $w.Height }
}
function Set-LayerOrder {
  if ($script:Hwnd -eq [IntPtr]::Zero) { return }
  $after = $script:Hwnd
  foreach ($n in @('aura', 'edge-top', 'edge-bottom', 'edge-left', 'edge-right', 'desktop', 'moment')) {
    $l = $script:Layers[$n]
    if ($l -and $l.win.IsVisible -and $l.win.Tag -is [IntPtr]) {
      [void][PaceOrb.Win]::SetWindowPos([IntPtr]$l.win.Tag, $after, 0, 0, 0, 0, 0x0013)
      $after = [IntPtr]$l.win.Tag
    }
  }
}
function Move-Layers {
  $l = $script:Layers['aura']
  if ($l) {
    $s = [double]$ui.Scale.ScaleX
    $l.scale.ScaleX = $s; $l.scale.ScaleY = $s
    $l.win.Width = 288 * $s; $l.win.Height = 288 * $s
    $l.win.Left = (Get-OrbLeft) + 48 * $s - 144 * $s
    $l.win.Top = (Get-OrbTop) + 48 * $s - 144 * $s
  }
  if ($script:Layers['edge-top']) {
    $wa2 = Get-WorkArea
    if ($wa2.Key -ne $script:EdgeArea) { Close-Edges }
  }
}
function Hide-All([string]$why) {
  $win.Hide()
  foreach ($n in @($script:Layers.Keys)) { $script:Layers[$n].win.Hide() }
  $script:SceneKey = ''; $script:WeatherKey = ''; $script:OutsideKey = ''; $script:WispKey = ''
  Update-Scene 0 0 'idle'
  $ui.Scene.Children.Clear(); $ui.Weather.Children.Clear()
  foreach ($n in @($script:Layers.Keys)) { if ($script:Layers[$n].outside) { $script:Layers[$n].outside.Children.Clear() } }
  Write-Heartbeat $why
}
function Show-All([string]$why) {
  $win.Show()
  $script:SceneKey = ''; $script:WeatherKey = ''; $script:OutsideKey = ''; $script:WispKey = ''; $script:DotKey = ''
  foreach ($n in @($script:Layers.Keys)) { if ($n -ne 'moment') { $script:Layers[$n].win.Show() } }
  Set-TopMost
  Write-Heartbeat $why
}

# ---------- aura layer: halo, pings, ripple, outside scene, companion, visitors, label ----------
function Get-Aura {
  $l = $script:Layers['aura']
  if ($l) { return $l }
  $w = New-LayerWindow 'aura' 288 288
  $root = [Windows.Controls.Canvas]::new(); $root.Width = 288; $root.Height = 288; $root.IsHitTestVisible = $false
  $sc = [Windows.Media.ScaleTransform]::new(1, 1); $root.LayoutTransform = $sc
  $halo = [Windows.Shapes.Ellipse]::new(); $halo.Width = 240; $halo.Height = 240
  [Windows.Controls.Canvas]::SetLeft($halo, 24); [Windows.Controls.Canvas]::SetTop($halo, 24)
  $hb = [Windows.Media.RadialGradientBrush]::new()
  foreach ($st in @(@(0.0, 0.34), @(0.45, 0.14), @(1.0, 0.0))) { [void]$hb.GradientStops.Add([Windows.Media.GradientStop]::new((Get-Color '#7A8290' $st[1]), $st[0])) }
  $halo.Fill = $hb; $halo.Visibility = 'Collapsed'
  $l = @{ win = $w; root = $root; scale = $sc; halo = $halo; haloBrush = $hb; haloHex = '#7A8290' }
  foreach ($n in @('outside', 'pings', 'wispHolder', 'visit', 'fx')) { $c = [Windows.Controls.Canvas]::new(); $c.Width = 288; $c.Height = 288; $l[$n] = $c }
  [void]$root.Children.Add($halo)
  foreach ($n in @('outside', 'pings', 'wispHolder', 'visit', 'fx')) { [void]$root.Children.Add($l[$n]) }
  $tag = [Windows.Controls.Border]::new(); $tag.Padding = [Windows.Thickness]::new(5, 0, 5, 1); $tag.CornerRadius = [Windows.CornerRadius]::new(5)
  $tag.Background = Get-Brush '#141820' 0.9; $tag.Opacity = 0
  $tt = [Windows.Controls.TextBlock]::new(); $tt.Foreground = Get-Brush '#F5F7FA'; $tt.FontSize = 8.5; $tag.Child = $tt
  [Windows.Controls.Canvas]::SetTop($tag, $A + 50)
  [void]$root.Children.Add($tag)
  $l.label = $tag; $l.labelText = $tt
  $w.Content = $root
  $script:Layers['aura'] = $l
  if ($script:SelfTesting) { $w.Left = -6000; $w.Top = 0 } else { Move-Layers }
  if ($win.IsVisible -or $script:SelfTesting) { $w.Show(); Set-LayerOrder }
  $l
}
function Test-AuraNeeded { (Test-On 'aura') -or (Test-On 'outside') -or (Test-On 'companion') -or (Test-On 'visitors') -or (Test-On 'ripple') }
function Show-Label([string]$text) {
  try {
    $l = Get-Aura
    $l.labelText.Text = $text
    $l.label.Measure([Windows.Size]::new([double]::PositiveInfinity, [double]::PositiveInfinity))
    [Windows.Controls.Canvas]::SetLeft($l.label, $A - $l.label.DesiredSize.Width / 2)
    $l.label.BeginAnimation([Windows.UIElement]::OpacityProperty, $null)
    $a = New-Anim 1 0 0.4 -begin 1.2
    $l.label.Opacity = 1
    $l.label.BeginAnimation([Windows.UIElement]::OpacityProperty, $a)
    $script:LabelUntil = [datetime]::UtcNow.AddSeconds(2)
  } catch {}
}
$script:LabelUntil = [datetime]::MinValue

function Update-Halo {
  $l = Get-Aura
  if (-not (Test-On 'aura')) { $l.halo.Visibility = 'Collapsed'; return }
  $l.halo.Visibility = 'Visible'
  $ld = Get-LookDef
  $hex = $ld.pal[$script:R.worst]
  if ($hex -eq $l.haloHex) { return }
  $l.haloHex = $hex
  $i = 0
  $alphas = @(0.34, 0.14, 0.0)
  foreach ($stop in $l.haloBrush.GradientStops) {
    $target = Get-Color $hex ($alphas[$i])
    if ((Test-Motion) -and (Test-Feat 'transitions')) {
      $ca = [Windows.Media.Animation.ColorAnimation]::new($target, [Windows.Duration]::new([TimeSpan]::FromSeconds(0.8)))
      $stop.BeginAnimation([Windows.Media.GradientStop]::ColorProperty, $ca)
    } else { $stop.BeginAnimation([Windows.Media.GradientStop]::ColorProperty, $null); $stop.Color = $target }
    $i++
  }
}
$script:LastPing = [datetime]::MinValue
function Start-Ping([string]$hex) {
  if (-not (Test-On 'aura') -or -not (Test-Motion)) { return }
  if (([datetime]::UtcNow - $script:LastPing).TotalSeconds -lt 2) { return }
  $script:LastPing = [datetime]::UtcNow
  $l = Get-Aura
  $c = New-Circle $A $A 100 $null (Get-Brush $hex) 1.4
  $st = [Windows.Media.ScaleTransform]::new(0.4, 0.4, 100.7, 100.7); $c.RenderTransform = $st
  Add-AuraFx $l.pings $c 1.0
  $st.BeginAnimation([Windows.Media.ScaleTransform]::ScaleXProperty, (New-Anim 0.4 1 0.9 -Ease))
  $st.BeginAnimation([Windows.Media.ScaleTransform]::ScaleYProperty, (New-Anim 0.4 1 0.9 -Ease))
  $c.BeginAnimation([Windows.UIElement]::OpacityProperty, (New-Anim 0.55 0 0.9))
}
function Add-AuraFx($canvas, $el, [double]$sec) { [void]$canvas.Children.Add($el); $el.Tag = [datetime]::UtcNow.AddSeconds($sec + 0.2) }
function Clear-AuraFx {
  $l = $script:Layers['aura']
  if (-not $l) { return }
  $now = [datetime]::UtcNow
  foreach ($cv in @($l.pings, $l.fx, $l.visit)) { foreach ($c in @($cv.Children)) { if ($c.Tag -is [datetime] -and $now -gt $c.Tag) { $cv.Children.Remove($c) } } }
}
function Start-Ripple {
  if (-not (Test-On 'ripple') -or -not (Test-Motion)) { return }
  $ld = Get-LookDef
  $l = Get-Aura
  $c = New-Circle $A $A 32 $null (Get-Brush $ld.text 0.7) 1.5
  $st = [Windows.Media.ScaleTransform]::new(1, 1, 32.75, 32.75); $c.RenderTransform = $st
  Add-AuraFx $l.fx $c 0.7
  $st.BeginAnimation([Windows.Media.ScaleTransform]::ScaleXProperty, (New-Anim 1 1.6 0.6 -Ease))
  $st.BeginAnimation([Windows.Media.ScaleTransform]::ScaleYProperty, (New-Anim 1 1.6 0.6 -Ease))
  $c.BeginAnimation([Windows.UIElement]::OpacityProperty, (New-Anim 0.8 0 0.6))
}

# ---------- inside-the-orb effects ----------
function Add-Fx($el, [double]$sec) {
  [void]$ui.Fx.Children.Add($el)
  $el.Tag = [datetime]::UtcNow.AddSeconds($sec + 0.2)
}
function Clear-OldFx {
  $now = [datetime]::UtcNow
  foreach ($c in @($ui.Fx.Children)) { if ($c.Tag -is [datetime] -and $now -gt $c.Tag) { $ui.Fx.Children.Remove($c) } }
}
function Start-Spark([double]$x, [double]$y, [string]$hex) {
  if (-not (Test-Motion)) { return }
  $c = New-Circle $x $y 3 $null (Get-Brush $hex) 1.2
  $st = [Windows.Media.ScaleTransform]::new(1, 1, 3.6, 3.6); $c.RenderTransform = $st
  Add-Fx $c 0.8
  $st.BeginAnimation([Windows.Media.ScaleTransform]::ScaleXProperty, (New-Anim 1 2.8 0.7))
  $st.BeginAnimation([Windows.Media.ScaleTransform]::ScaleYProperty, (New-Anim 1 2.8 0.7))
  $c.BeginAnimation([Windows.UIElement]::OpacityProperty, (New-Anim 0.95 0 0.7))
}
function Start-Celebration {
  if (-not (Test-On 'celebrate') -or -not (Test-Motion)) { return }
  $L = Get-LookDef
  $cols = @($L.pal.good, '#FFFFFF', $L.pal.warn)
  for ($k = 0; $k -lt 12; $k++) {
    $a = $k * 2 * [Math]::PI / 12
    $p = Get-Pt $R5 ($k / 12)
    $c = New-Circle $p[0] $p[1] 1.3 (Get-Brush $cols[$k % 3])
    $tt = [Windows.Media.TranslateTransform]::new(); $c.RenderTransform = $tt
    Add-Fx $c 1.1
    $tt.BeginAnimation([Windows.Media.TranslateTransform]::XProperty, (New-Anim 0 (16 * [Math]::Sin($a)) 1.0 -Ease))
    $tt.BeginAnimation([Windows.Media.TranslateTransform]::YProperty, (New-Anim 0 (-16 * [Math]::Cos($a)) 1.0 -Ease))
    $c.BeginAnimation([Windows.UIElement]::OpacityProperty, (New-Anim 1 0 1.0))
  }
}
function Start-ShootingStar {
  if ($state.look -ne 'sky' -or -not (Test-Motion)) { return }
  $s = New-PathShape 'M 22,30 L 29,27' $null (Get-Brush '#FFFFFF') 1.2
  $tt = [Windows.Media.TranslateTransform]::new(); $s.RenderTransform = $tt
  Add-Fx $s 1
  $tt.BeginAnimation([Windows.Media.TranslateTransform]::XProperty, (New-Anim 0 34 0.9))
  $tt.BeginAnimation([Windows.Media.TranslateTransform]::YProperty, (New-Anim 0 15 0.9))
  $s.BeginAnimation([Windows.UIElement]::OpacityProperty, (New-Anim 1 0 0.9))
}
function Start-PanelSlide {
  if (-not (Test-Feat 'transitions') -or -not (Test-Motion)) { return }
  $from = if ($ui.Root.FlowDirection -eq 'RightToLeft') { 8 } else { -8 }
  $ui.PanelShift.BeginAnimation([Windows.Media.TranslateTransform]::XProperty, (New-Anim $from 0 0.18 -Ease))
  $ui.Panel.BeginAnimation([Windows.UIElement]::OpacityProperty, (New-Anim 0 1 0.18))
}

# ---------- outside the orb (spec 17.2) ----------
$script:OutsideKey = ''
function Update-Outside {
  $on = Test-On 'outside'
  $l = $script:Layers['aura']
  if (-not $on) { if ($l) { $l.outside.Children.Clear() }; $script:OutsideKey = ''; return }
  $l = Get-Aura
  $R = $script:R
  $anim = Test-Motion
  $wx = if (Test-On 'weather') { $R.weather } else { 'good' }
  $evening = (Get-Date).Hour -ge 18 -or (Get-Date).Hour -lt 5
  $working = $R.working -gt 0
  $key = '{0}|{1}|{2}|{3}|{4}' -f $state.look, $wx, $anim, $evening, $working
  if ($key -eq $script:OutsideKey) { return }
  $script:OutsideKey = $key
  $c = $l.outside
  $c.Children.Clear()
  $speed = switch ($wx) { 'warn' { 1.5 } 'serious' { 2.0 } default { 1.0 } }
  $still = $wx -eq 'usedup' -or -not $anim
  switch ($state.look) {
    'glass' {
      Set-Seed 3
      for ($i = 0; $i -lt 16; $i++) {
        $ang = (Rnd) * 6.283; $d = 52 + (Rnd) * 80
        $m = New-Circle ($A + $d * [Math]::Cos($ang)) ($A + $d * [Math]::Sin($ang)) (1 + (Rnd) * 1.6) (Get-Brush '#FFFFFF')
        $m.Opacity = 0.12 + (Rnd) * 0.2
        [void]$c.Children.Add($m)
        if (-not $still) {
          $tt = [Windows.Media.TranslateTransform]::new(); $m.RenderTransform = $tt
          $dur = (8 + 6 * (Rnd)) / $speed
          $tt.BeginAnimation([Windows.Media.TranslateTransform]::XProperty, (New-Anim -10 10 $dur -Reverse -Forever -begin ((Rnd) * 2)))
          $tt.BeginAnimation([Windows.Media.TranslateTransform]::YProperty, (New-Anim -6 6 ($dur * 0.7) -Reverse -Forever))
        }
      }
    }
    'snow' {
      Set-Seed 11
      $w = Get-SnowWind $wx
      for ($i = 0; $i -lt 16; $i++) {
        $ang = (Rnd) * 6.283; $d = 52 + (Rnd) * 80
        $x = $A + $d * [Math]::Cos($ang); $y = $A + $d * [Math]::Sin($ang); $len = 2 + (Rnd) * 3
        $f = if ($w.slant -gt 0) { New-PathShape ([string]::Format($Inv, 'M {0},{1} l {2},{3}', $x, $y, (-$len * 0.45), $len)) $null (Get-Brush '#FFFFFF') 1.3 } else { New-Circle $x $y (0.6 + (Rnd) * 0.8) (Get-Brush '#FFFFFF') }
        $f.Opacity = 0.35 + (Rnd) * 0.5
        [void]$c.Children.Add($f)
        if (-not $w.still -and $anim) {
          $tt = [Windows.Media.TranslateTransform]::new(); $f.RenderTransform = $tt
          $dur = (4 + 3 * (Rnd)) / $w.speed
          $dx = -30 * [Math]::Tan($w.slant * [Math]::PI / 180)
          $tt.BeginAnimation([Windows.Media.TranslateTransform]::YProperty, (New-Anim -15 15 $dur -Forever -begin ((Rnd) * $dur)))
          if ($dx -ne 0) { $tt.BeginAnimation([Windows.Media.TranslateTransform]::XProperty, (New-Anim (-$dx / 2) ($dx / 2) $dur -Forever)) }
        }
      }
    }
    'sky' {
      Set-Seed 5
      for ($i = 0; $i -lt 16; $i++) {
        $ang = (Rnd) * 6.283; $d = 52 + (Rnd) * 80
        $s = New-Circle ($A + $d * [Math]::Cos($ang)) ($A + $d * [Math]::Sin($ang)) (0.6 + (Rnd) * 1.1) (Get-Brush '#FFFFFF')
        $s.Opacity = 0.35 + (Rnd) * 0.6
        [void]$c.Children.Add($s)
        if ($i -lt 3 -and $anim) { $s.BeginAnimation([Windows.UIElement]::OpacityProperty, (New-Anim 0.2 1 (1.5 + $i * 0.5) -Reverse -Forever)) }
      }
    }
    'garden' {
      Set-Seed 17
      for ($i = 0; $i -lt 12; $i++) {
        $ang = (Rnd) * 6.283; $d = 52 + (Rnd) * 80
        $x = $A + $d * [Math]::Cos($ang); $y = $A + $d * [Math]::Sin($ang)
        if ($evening) {
          $p = New-Circle $x $y 1.2 (Get-Brush '#F7E37A')
          [void]$c.Children.Add($p)
          if ($anim) {
            $p.BeginAnimation([Windows.UIElement]::OpacityProperty, (New-Anim 0.1 1 (1 + (Rnd)) -Reverse -Forever))
            $tt = [Windows.Media.TranslateTransform]::new(); $p.RenderTransform = $tt
            $tt.BeginAnimation([Windows.Media.TranslateTransform]::XProperty, (New-Anim -8 8 (5 + 3 * (Rnd)) -Reverse -Forever))
          }
        } else {
          $p = [Windows.Shapes.Ellipse]::new(); $p.Width = 6; $p.Height = 3; $p.Fill = Get-Brush '#D9778F'; $p.Opacity = 0.5 + (Rnd) * 0.4
          [Windows.Controls.Canvas]::SetLeft($p, $x - 3); [Windows.Controls.Canvas]::SetTop($p, $y - 1.5)
          $grp = [Windows.Media.TransformGroup]::new()
          $rt = [Windows.Media.RotateTransform]::new((Rnd) * 180, 3, 1.5); $tt = [Windows.Media.TranslateTransform]::new()
          [void]$grp.Children.Add($rt); [void]$grp.Children.Add($tt); $p.RenderTransform = $grp
          [void]$c.Children.Add($p)
          if (-not $still) {
            $dur = (6 + 4 * (Rnd)) / $speed
            $tt.BeginAnimation([Windows.Media.TranslateTransform]::YProperty, (New-Anim -20 20 $dur -Forever -begin ((Rnd) * $dur)))
            $tt.BeginAnimation([Windows.Media.TranslateTransform]::XProperty, (New-Anim -6 6 ($dur / 2) -Reverse -Forever))
            $rt.BeginAnimation([Windows.Media.RotateTransform]::AngleProperty, (New-Anim 0 360 $dur -Forever))
          }
        }
      }
    }
    'terminal' {
      if (-not $working) { return }
      Set-Seed 31
      foreach ($x in @(34, 58, 82, 206, 230, 254)) {
        $col = [Windows.Controls.Canvas]::new()
        $top = 30 + (Rnd) * 90; $n = 5 + [int][Math]::Floor((Rnd) * 7)
        for ($i = 0; $i -lt $n; $i++) {
          $r = [Windows.Shapes.Rectangle]::new(); $r.Width = 5; $r.Height = 7; $r.RadiusX = 1; $r.RadiusY = 1
          $r.Fill = Get-Brush '#39FF7A'; $r.Opacity = 0.12 + 0.6 * ($i + 1) / $n
          [Windows.Controls.Canvas]::SetLeft($r, $x); [Windows.Controls.Canvas]::SetTop($r, $top + $i * 11)
          [void]$col.Children.Add($r)
        }
        [void]$c.Children.Add($col)
        if ($anim) { $tt = [Windows.Media.TranslateTransform]::new(); $col.RenderTransform = $tt; $tt.BeginAnimation([Windows.Media.TranslateTransform]::YProperty, (New-Anim -20 40 (2.5 + (Rnd) * 1.5) -Forever)) }
      }
    }
  }
}

# ---------- companion: the wisp (spec 17.4) ----------
$script:WispKey = ''
$script:RestSince = $null
$script:LastFinishedAt = [datetime]::MinValue
function Update-Companion {
  $l = $script:Layers['aura']
  if (-not (Test-On 'companion')) { if ($l) { $l.wispHolder.Children.Clear() }; $script:WispKey = ''; return }
  $l = Get-Aura
  $R = $script:R
  $ld = Get-LookDef
  $now = [datetime]::UtcNow
  $col = if ($R.stale) { '#7A8290' } elseif ($ld.light) { '#2F6F8F' } else { '#BFEFFF' }
  $mode = 'rest'; $angle = 0.0; $radius = 54.0; $lap = 0.0
  if ($R.asks -gt 0) {
    $asker = $R.askers | Sort-Object { $_.askAt } -Descending | Select-Object -First 1
    $mode = 'needs'; $radius = 52.0
    $angle = if ($script:DotPos.ContainsKey($asker.prefix)) { 360.0 * $script:DotPos[$asker.prefix] } else { 0.0 }
  } elseif (($now - $script:LastFinishedAt).TotalSeconds -lt 3) {
    $mode = 'finished'; $radius = 58.0
  } elseif ($R.working -gt 0) {
    $mode = 'work'; $radius = 58.0
    $lap = if ($R.working -ge 3) { 3.5 } elseif ($R.working -eq 2) { 5.0 } else { 8.0 }
  }
  if ($mode -eq 'rest') { if (-not $script:RestSince) { $script:RestSince = $now } } else { $script:RestSince = $null }
  $sleepy = $mode -eq 'rest' -and $script:RestSince -and ($now - $script:RestSince).TotalMinutes -ge 10
  $anim = Test-Motion
  $key = '{0}|{1}|{2}|{3}|{4}|{5}|{6}' -f $mode, [int]$angle, $lap, $col, $sleepy, $anim, $ld.light
  if ($key -eq $script:WispKey) { return }
  $script:WispKey = $key
  $h = $l.wispHolder
  $h.Children.Clear()
  # holder rotates round the aura centre; the wisp counter-rotates so it stays upright.
  $orbit = [Windows.Controls.Canvas]::new(); $orbit.Width = 288; $orbit.Height = 288
  $rot = [Windows.Media.RotateTransform]::new($angle, $A, $A); $orbit.RenderTransform = $rot
  $wisp = [Windows.Controls.Canvas]::new()
  [Windows.Controls.Canvas]::SetLeft($wisp, $A); [Windows.Controls.Canvas]::SetTop($wisp, $A - $radius)
  $grp = [Windows.Media.TransformGroup]::new()
  $breath = [Windows.Media.ScaleTransform]::new(1, 1); $counter = [Windows.Media.RotateTransform]::new(-$angle); $bob = [Windows.Media.TranslateTransform]::new()
  [void]$grp.Children.Add($breath); [void]$grp.Children.Add($counter); [void]$grp.Children.Add($bob)
  $wisp.RenderTransform = $grp
  $b = Get-Brush $col
  if ($mode -eq 'work' -or $mode -eq 'finished') { [void]$wisp.Children.Add((New-PathShape 'M 0,0 Q -4,0.6 -8,2.2' $null (Get-Brush $col 0.5) 2.2)) }
  [void]$wisp.Children.Add((New-Circle 0 0 7.5 (Get-Brush $col 0.3)))
  [void]$wisp.Children.Add((New-Circle 0 0 3.6 $b))
  $eye = Get-Brush '#0C0F15'
  if ($mode -eq 'rest') { [void]$wisp.Children.Add((New-PathShape 'M -2.2,-0.2 h 1.6 M 0.6,-0.2 h 1.6' $null $eye 0.8)) }
  else { [void]$wisp.Children.Add((New-Circle -1.3 -0.5 0.8 $eye)); [void]$wisp.Children.Add((New-Circle 1.3 -0.5 0.8 $eye)) }
  if ($mode -eq 'needs') {
    $ex = New-Text '!' 11 (Get-Brush $(if ($ld.light) { '#1D2128' } else { '#FFFFFF' })) -2 -22
    $ex.FontWeight = 'Bold'
    [void]$wisp.Children.Add($ex)
  }
  [void]$orbit.Children.Add($wisp)
  [void]$h.Children.Add($orbit)
  $wisp.Opacity = if ($sleepy) { 0.4 } else { 1.0 }
  if (-not $anim) { return }
  switch ($mode) {
    'work' {
      $rot.BeginAnimation([Windows.Media.RotateTransform]::AngleProperty, (New-Anim 0 360 $lap -Forever))
      $counter.BeginAnimation([Windows.Media.RotateTransform]::AngleProperty, (New-Anim 0 -360 $lap -Forever))
    }
    'needs' { $bob.BeginAnimation([Windows.Media.TranslateTransform]::YProperty, (New-Anim -3 3 0.333 -Reverse -Forever)) }
    'finished' {
      $loop = [Windows.Media.RotateTransform]::new(0, 0, 6); [void]$grp.Children.Add($loop)
      $loop.BeginAnimation([Windows.Media.RotateTransform]::AngleProperty, (New-Anim 0 360 0.9 -Ease))
    }
    'rest' {
      $breath.BeginAnimation([Windows.Media.ScaleTransform]::ScaleXProperty, (New-Anim 1 1.08 4 -Reverse -Forever))
      $breath.BeginAnimation([Windows.Media.ScaleTransform]::ScaleYProperty, (New-Anim 1 1.08 4 -Reverse -Forever))
    }
  }
}

# ---------- visitors (spec 17.5) ----------
$script:LastVisitor = [datetime]::MinValue
function Start-Visitor([string]$why) {
  if (-not (Test-On 'visitors') -or -not (Test-Motion)) { return }
  if ($script:R.asks -gt 0) { return }
  if (([datetime]::UtcNow - $script:LastVisitor).TotalMinutes -lt 30) { return }
  $script:LastVisitor = [datetime]::UtcNow
  Write-OrbLog "visitor $($state.look) ($why)"
  $l = Get-Aura
  $g = New-VisitorShape $state.look
  Add-AuraFx $l.visit $g 4.2
  $fade = [Windows.Media.Animation.DoubleAnimationUsingKeyFrames]::new(); $fade.Duration = [Windows.Duration]::new([TimeSpan]::FromSeconds(4))
  foreach ($kf in @(@(0, 0), @(1, 0.4), @(1, 3.4), @(0, 4))) { [void]$fade.KeyFrames.Add([Windows.Media.Animation.LinearDoubleKeyFrame]::new($kf[0], [Windows.Media.Animation.KeyTime]::FromTimeSpan([TimeSpan]::FromSeconds($kf[1])))) }
  [Windows.Media.Animation.Timeline]::SetDesiredFrameRate($fade, $script:FrameRate)
  $g.BeginAnimation([Windows.UIElement]::OpacityProperty, $fade)
  $tt = $g.RenderTransform
  switch ($state.look) {
    'glass'    { $tt.BeginAnimation([Windows.Media.TranslateTransform]::XProperty, (New-Anim -60 80 4)) }
    'snow'     { $tt.BeginAnimation([Windows.Media.TranslateTransform]::YProperty, (New-Anim 18 0 0.6 -Ease)) }
    'sky'      { $tt.BeginAnimation([Windows.Media.TranslateTransform]::XProperty, (New-Anim -30 40 4)); $tt.BeginAnimation([Windows.Media.TranslateTransform]::YProperty, (New-Anim -18 24 4)) }
    'garden'   { $tt.BeginAnimation([Windows.Media.TranslateTransform]::XProperty, (New-Anim -20 20 2 -Reverse)); $tt.BeginAnimation([Windows.Media.TranslateTransform]::YProperty, (New-Anim 0 -14 1 -Reverse -begin 0.5)) }
    'terminal' { }
  }
}
function New-VisitorShape([string]$look) {
  # Path data from the effects mock, in aura units.
  $g = [Windows.Controls.Canvas]::new(); $g.RenderTransform = [Windows.Media.TranslateTransform]::new()
  switch ($look) {
    'glass' {
      foreach ($c in @(@('#FF6B6B', 0), @('#FFD166', 1.6), @('#6BD3FF', 3.2), @('#B48CFF', 4.8))) {
        [void]$g.Children.Add((New-PathShape ([string]::Format($Inv, 'M 70,{0} L 118,{1}', (60 + $c[1]), (46 + $c[1]))) $null (Get-Brush $c[0] 0.7) 1.4))
      }
      [void]$g.Children.Add((New-PathShape 'M 116,40 l 6,10 l -12,0 z' (Get-Brush '#FFFFFF' 0.85)))
    }
    'snow' {
      $s = [Windows.Controls.Canvas]::new(); [Windows.Controls.Canvas]::SetLeft($s, 214); [Windows.Controls.Canvas]::SetTop($s, 196)
      $white = Get-Brush '#EEF4FB'; $ink = Get-Brush '#1D2128'
      [void]$s.Children.Add((New-Circle 0 14 9 $white)); [void]$s.Children.Add((New-Circle 0 1 6.2 $white))
      $hat = [Windows.Shapes.Rectangle]::new(); $hat.Width = 10; $hat.Height = 5; $hat.Fill = $ink; [Windows.Controls.Canvas]::SetLeft($hat, -5); [Windows.Controls.Canvas]::SetTop($hat, -9.5); [void]$s.Children.Add($hat)
      $brim = [Windows.Shapes.Rectangle]::new(); $brim.Width = 15; $brim.Height = 1.6; $brim.Fill = $ink; [Windows.Controls.Canvas]::SetLeft($brim, -7.5); [Windows.Controls.Canvas]::SetTop($brim, -5); [void]$s.Children.Add($brim)
      [void]$s.Children.Add((New-Circle -2 0 0.9 $ink)); [void]$s.Children.Add((New-Circle 2 0 0.9 $ink))
      [void]$s.Children.Add((New-PathShape 'M 0,2 l 5,1.2 l -5,0.8 z' (Get-Brush '#F18A59')))
      [void]$g.Children.Add($s)
    }
    'sky' {
      $lg = [Windows.Media.LinearGradientBrush]::new((Get-Color '#FFFFFF' 0), (Get-Color '#FFFFFF' 0.9), [Windows.Point]::new(0, 0), [Windows.Point]::new(1, 1))
      [void]$g.Children.Add((New-PathShape 'M 30,36 L 92,74' $null $lg 2.2))
      [void]$g.Children.Add((New-Circle 92 74 2.6 (Get-Brush '#FFFFFF')))
    }
    'garden' {
      $b = [Windows.Controls.Canvas]::new(); [Windows.Controls.Canvas]::SetLeft($b, 70); [Windows.Controls.Canvas]::SetTop($b, 84)
      $b.RenderTransform = [Windows.Media.RotateTransform]::new(-18)
      [void]$b.Children.Add((New-PathShape 'M 0,0 l -9,-7 l 1,10 z M 0,0 l 9,-7 l -1,10 z' (Get-Brush '#E08A2E')))
      [void]$b.Children.Add((New-PathShape 'M 0,0 l -6,6 l 4,2 z M 0,0 l 6,6 l -4,2 z' (Get-Brush '#C96A1C')))
      [void]$b.Children.Add((New-PathShape 'M -0.7,-3 h 1.4 v 9 h -1.4 z' (Get-Brush '#2B2A26')))
      [void]$g.Children.Add($b)
    }
    'terminal' {
      $t = New-Text '>_ done' 13 (Get-Brush '#39FF7A') 196 218 'Consolas'
      $clip = [Windows.Media.RectangleGeometry]::new([Windows.Rect]::new(196, 210, 0, 30))
      $t.Clip = $clip
      [void]$g.Children.Add($t)
      $ra = [Windows.Media.Animation.RectAnimation]::new([Windows.Rect]::new(196, 210, 0, 30), [Windows.Rect]::new(196, 210, 70, 30), [Windows.Duration]::new([TimeSpan]::FromSeconds(0.8)))
      $clip.BeginAnimation([Windows.Media.RectangleGeometry]::RectProperty, $ra)
    }
  }
  $g
}

# ---------- edge glow (spec 17.6) ----------
$script:EdgeArea = ''
$script:EdgeBase = @{ hex = ''; op = -1.0 }
function Close-Edges { foreach ($s in @('top', 'bottom', 'left', 'right')) { Close-Layer "edge-$s" }; $script:EdgeArea = ''; $script:EdgeBase = @{ hex = ''; op = -1.0 } }
function New-EdgeBrush([string]$side, [string]$hex) {
  $pts = switch ($side) { 'top' { @(0.5, 0, 0.5, 1) } 'bottom' { @(0.5, 1, 0.5, 0) } 'left' { @(0, 0.5, 1, 0.5) } default { @(1, 0.5, 0, 0.5) } }
  $b = [Windows.Media.LinearGradientBrush]::new((Get-Color $hex 1), (Get-Color $hex 0), [Windows.Point]::new($pts[0], $pts[1]), [Windows.Point]::new($pts[2], $pts[3]))
  $b.Freeze(); $b
}
function New-EdgeContent([string]$side, [double]$len, [double]$thick) {
  # Base (steady), Pulse (events) and Run (the needs-you runner): used live and by the self-test.
  $g = [Windows.Controls.Grid]::new()
  $base = [Windows.Shapes.Rectangle]::new(); $base.Opacity = 0
  $pulse = [Windows.Shapes.Rectangle]::new(); $pulse.Opacity = 0
  $run = [Windows.Controls.Canvas]::new(); $run.ClipToBounds = $true
  [void]$g.Children.Add($base); [void]$g.Children.Add($pulse); [void]$g.Children.Add($run)
  @{ grid = $g; base = $base; pulse = $pulse; run = $run; side = $side; len = $len; thick = $thick }
}
function Get-Edges {
  if ($script:Layers['edge-top']) { return }
  $wa2 = Get-WorkArea
  $t = 28.0
  foreach ($s in @('top', 'bottom', 'left', 'right')) {
    $vertical = $s -eq 'left' -or $s -eq 'right'
    $w = if ($vertical) { $t } else { $wa2.W }; $h = if ($vertical) { $wa2.H } else { $t }
    $lw = New-LayerWindow "edge-$s" $w $h
    $lw.Left = switch ($s) { 'right' { $wa2.L + $wa2.W - $t } default { $wa2.L } }
    $lw.Top = switch ($s) { 'bottom' { $wa2.T + $wa2.H - $t } default { $wa2.T } }
    $ec = New-EdgeContent $s $(if ($vertical) { $wa2.H } else { $wa2.W }) $t
    $lw.Content = $ec.grid
    $script:Layers["edge-$s"] = @{ win = $lw; edge = $ec }
    if ($win.IsVisible) { $lw.Show() }
  }
  $script:EdgeArea = $wa2.Key
  Set-LayerOrder
}
function Get-EdgeList { @('top', 'right', 'bottom', 'left') | ForEach-Object { $script:Layers["edge-$_"] } | Where-Object { $_ } | ForEach-Object { $_.edge } }
function Set-EdgeBase($edges, [string]$hex, [double]$op) {
  foreach ($e in $edges) { $e.base.Fill = New-EdgeBrush $e.side $hex; $e.base.Opacity = $op }
}
function Start-EdgePulse($edges, [string]$hex, [double]$from, [double]$to, [double]$sec, [double]$stagger = 0) {
  $i = 0
  foreach ($e in $edges) {
    $e.pulse.Fill = New-EdgeBrush $e.side $hex
    if ($script:SelfTesting -or -not (Test-Motion)) { $e.pulse.Opacity = $from; continue }
    $a = New-Anim $from $to $sec -begin ($i * $stagger); $a.FillBehavior = 'Stop'
    $e.pulse.Opacity = $to
    $e.pulse.BeginAnimation([Windows.UIElement]::OpacityProperty, $a)
    $i++
  }
}
function Start-EdgeRunner($e) {
  $e.run.Children.Clear()
  $vertical = $e.side -eq 'left' -or $e.side -eq 'right'
  $r = [Windows.Shapes.Rectangle]::new()
  if ($vertical) { $r.Width = $e.thick; $r.Height = 200 } else { $r.Width = 200; $r.Height = $e.thick }
  $sp = if ($vertical) { @(0.5, 0, 0.5, 1) } else { @(0, 0.5, 1, 0.5) }
  $lg = [Windows.Media.LinearGradientBrush]::new(); $lg.StartPoint = [Windows.Point]::new($sp[0], $sp[1]); $lg.EndPoint = [Windows.Point]::new($sp[2], $sp[3])
  foreach ($st in @(@(0, 0), @(0.5, 0.85), @(1, 0))) { [void]$lg.GradientStops.Add([Windows.Media.GradientStop]::new((Get-Color '#FFFFFF' $st[1]), $st[0])) }
  $r.Fill = $lg
  $r.OpacityMask = New-EdgeBrush $e.side '#FFFFFF'
  [void]$e.run.Children.Add($r)
  $tt = [Windows.Media.TranslateTransform]::new(); $r.RenderTransform = $tt
  $prop = if ($vertical) { [Windows.Media.TranslateTransform]::YProperty } else { [Windows.Media.TranslateTransform]::XProperty }
  if ($script:SelfTesting -or -not (Test-Motion)) { $tt.SetValue($prop, $e.len * 0.6); return }
  $a = New-Anim -200 $e.len 1.2
  $a.RepeatBehavior = [Windows.Media.Animation.RepeatBehavior]::new(2)
  $tt.BeginAnimation($prop, $a)
}
function Get-NearestEdge {
  $wa2 = Get-WorkArea; $s = [double]$ui.Scale.ScaleX
  $cx = (Get-OrbLeft) + 48 * $s; $cy = (Get-OrbTop) + 48 * $s
  $d = @{ left = $cx - $wa2.L; right = $wa2.L + $wa2.W - $cx; top = $cy - $wa2.T; bottom = $wa2.T + $wa2.H - $cy }
  ($d.GetEnumerator() | Sort-Object Value | Select-Object -First 1).Key
}
function Update-Edges {
  if (-not (Test-On 'edgeGlow') -or $script:Fullscreen) { if ($script:Layers['edge-top']) { Close-Edges }; return }
  Get-Edges
  $R = $script:R
  $L = Get-LookDef
  $hex = $Dark.serious; $op = 0.0
  $coralLive = ($R.five -and $R.five.level -eq 'serious' -and $R.five.used -lt 100) -or ($R.seven -and $R.seven.level -eq 'serious' -and $R.seven.used -lt 100)
  if (-not $R.stale -and $R.usedUp) { $op = 0.2 }
  elseif (-not $R.stale -and $coralLive) { $op = 0.35 }
  elseif ($state.edgeMode -eq 'always') { $hex = $Dark[$R.worst]; $op = 0.15 }
  if ($state.edgeMode -eq 'always' -and $op -lt 0.15) { $hex = $Dark[$R.worst]; $op = 0.15 }
  if ($hex -ne $script:EdgeBase.hex -or $op -ne $script:EdgeBase.op) {
    Set-EdgeBase (Get-EdgeList) $hex $op
    $script:EdgeBase = @{ hex = $hex; op = $op }
  }
}
function Invoke-EdgeEvent([string]$kind, [string]$level) {
  if (-not (Test-On 'edgeGlow') -or $script:Fullscreen) { return }
  Get-Edges
  $edges = Get-EdgeList
  switch ($kind) {
    'level' {
      if ($level -eq 'warn') { Start-EdgePulse $edges $Dark.warn 0.5 0 10 }
      elseif ($level -eq 'serious') { Start-EdgePulse $edges $Dark.serious 0.6 0 1.5 }
    }
    'needs' { $side = Get-NearestEdge; $e = $script:Layers["edge-$side"].edge; if ($e) { Start-EdgeRunner $e } }
    'reset' { Start-EdgePulse $edges $Dark.good 0.5 0 1.5 0.3 }
  }
}

# ---------- big moments (spec 17.7) ----------
function Start-BigMoment {
  if (-not (Test-On 'bigMoments') -or -not (Test-Motion) -or $script:Fullscreen) { return $false }
  Close-Layer 'moment'
  $wa2 = Get-WorkArea
  $lw = New-LayerWindow 'moment' $wa2.W $wa2.H
  $lw.Left = $wa2.L; $lw.Top = $wa2.T
  $c = [Windows.Controls.Canvas]::new()
  Set-Seed ([long]([datetime]::UtcNow.Ticks % 100000 + 1))
  $cols = @('#46E6A0', '#FBB315', '#B48CFF', '#6BC8FF')
  for ($b = 0; $b -lt 4; $b++) {
    $x = $wa2.W * (0.15 + 0.7 * (Rnd)); $y = $wa2.H * (0.08 + 0.58 * (Rnd))
    $burst = [Windows.Controls.Canvas]::new()
    for ($k = 0; $k -lt 14; $k++) {
      $a = $k * 2 * [Math]::PI / 14
      [void]$burst.Children.Add((New-PathShape ([string]::Format($Inv, 'M {0},{1} L {2},{3}', ($x + 12 * [Math]::Cos($a)), ($y + 12 * [Math]::Sin($a)), ($x + 46 * [Math]::Cos($a)), ($y + 46 * [Math]::Sin($a)))) $null (Get-Brush $cols[$b]) 2))
    }
    $st = [Windows.Media.ScaleTransform]::new(0.2, 0.2, $x, $y); $burst.RenderTransform = $st
    $burst.Opacity = 0
    [void]$c.Children.Add($burst)
    $begin = $b * 0.35
    $st.BeginAnimation([Windows.Media.ScaleTransform]::ScaleXProperty, (New-Anim 0.2 1.2 0.9 -Ease -begin $begin))
    $st.BeginAnimation([Windows.Media.ScaleTransform]::ScaleYProperty, (New-Anim 0.2 1.2 0.9 -Ease -begin $begin))
    $fade = [Windows.Media.Animation.DoubleAnimationUsingKeyFrames]::new()
    foreach ($kf in @(@(0, 0), @(0, $begin), @(1, $begin + 0.1), @(0, $begin + 1.4))) { [void]$fade.KeyFrames.Add([Windows.Media.Animation.LinearDoubleKeyFrame]::new($kf[0], [Windows.Media.Animation.KeyTime]::FromTimeSpan([TimeSpan]::FromSeconds($kf[1])))) }
    $burst.BeginAnimation([Windows.UIElement]::OpacityProperty, $fade)
  }
  if (-not (Test-On 'edgeGlow')) {
    $rim = [Windows.Shapes.Rectangle]::new(); $rim.Width = $wa2.W; $rim.Height = $wa2.H; $rim.Stroke = Get-Brush $Dark.good 0.8; $rim.StrokeThickness = 10
    [void]$c.Children.Add($rim)
    $rim.BeginAnimation([Windows.UIElement]::OpacityProperty, (New-Anim 1 0 1.5))
  }
  $lw.Content = $c
  $lw.Show()
  $script:Layers['moment'] = @{ win = $lw }
  Set-LayerOrder
  $t = [Windows.Threading.DispatcherTimer]::new(); $t.Interval = [TimeSpan]::FromSeconds(2.5)
  $t.Add_Tick({ param($s, $e) $s.Stop(); Close-Layer 'moment' })
  $t.Start()
  Write-OrbLog 'big moment: 5-hour reset'
  $true
}

# ---------- desktop weather, experimental (spec 17.8) ----------
$script:DesktopKey = ''
function Update-DesktopWeather {
  if (-not (Test-On 'desktopWeather') -or $script:Fullscreen) { if ($script:Layers['desktop']) { Close-Layer 'desktop' }; $script:DesktopKey = ''; return }
  $R = $script:R
  $fill = if ($R.fullest) { $R.fullest.fill } else { 0.0 }
  $n = [int][Math]::Round(10 + 50 * $fill)
  $anim = Test-Motion
  $key = '{0}|{1}|{2}' -f $state.look, [int]($n / 5), $anim
  if ($key -eq $script:DesktopKey -and $script:Layers['desktop']) { return }
  $script:DesktopKey = $key
  Close-Layer 'desktop'
  $wa2 = Get-WorkArea
  $lw = New-LayerWindow 'desktop' $wa2.W $wa2.H
  $lw.Left = $wa2.L; $lw.Top = $wa2.T
  $c = [Windows.Controls.Canvas]::new()
  $L = Get-LookDef
  Set-Seed 77
  for ($i = 0; $i -lt $n; $i++) {
    $x = (Rnd) * $wa2.W; $y = (Rnd) * $wa2.H
    $p = New-Circle $x $y (0.8 + (Rnd) * 1.4) (Get-Brush $L.particle)
    $p.Opacity = 0.25 + (Rnd) * 0.35
    [void]$c.Children.Add($p)
    if ($anim) {
      $tt = [Windows.Media.TranslateTransform]::new(); $p.RenderTransform = $tt
      $dur = 14 + 10 * (Rnd)
      $tt.BeginAnimation([Windows.Media.TranslateTransform]::YProperty, (New-Anim (-$y - 10) ($wa2.H - $y + 10) $dur -Forever -begin ((Rnd) * $dur)))
    }
  }
  $lw.Content = $c
  if ($win.IsVisible) { $lw.Show() }
  $script:Layers['desktop'] = @{ win = $lw }
  Set-LayerOrder
}

# ---------- sounds (spec 10) ----------
$script:Player = $null
$script:ToneCache = @{}
$script:LastSound = [datetime]::MinValue
$script:SoundKeys = @{}
function New-ToneBytes([object[]]$parts) {
  $rate = 22050
  $samples = New-Object System.Collections.Generic.List[int16]
  foreach ($p in $parts) {
    $f = [double]$p[0]; $n = [int]($rate * [double]$p[1] / 1000); $fade = [int]($rate * 0.008)
    for ($i = 0; $i -lt $n; $i++) {
      $env = 1.0
      if ($i -lt $fade) { $env = $i / $fade } elseif ($i -gt $n - $fade) { $env = ($n - $i) / $fade }
      $v = 0.0
      if ($f -gt 0) { $v = 0.25 * 32767 * [Math]::Sin(2 * [Math]::PI * $f * $i / $rate) * $env }
      $samples.Add([int16]$v)
    }
  }
  $ms = [IO.MemoryStream]::new(); $bw = [IO.BinaryWriter]::new($ms)
  $data = $samples.Count * 2
  $bw.Write([Text.Encoding]::ASCII.GetBytes('RIFF')); $bw.Write([int](36 + $data)); $bw.Write([Text.Encoding]::ASCII.GetBytes('WAVE'))
  $bw.Write([Text.Encoding]::ASCII.GetBytes('fmt ')); $bw.Write([int]16); $bw.Write([int16]1); $bw.Write([int16]1)
  $bw.Write([int]$rate); $bw.Write([int]($rate * 2)); $bw.Write([int16]2); $bw.Write([int16]16)
  $bw.Write([Text.Encoding]::ASCII.GetBytes('data')); $bw.Write([int]$data)
  foreach ($s in $samples) { $bw.Write([int16]$s) }
  $bw.Flush(); $ms.ToArray()
}
$Tones = @{
  needs    = @(@(660, 90), @(880, 90))
  finished = @(, @(523, 120))
  warn     = @(, @(440, 120))
  serious  = @(@(330, 100), @(0, 60), @(330, 100))
  reset    = @(@(523, 80), @(659, 80), @(784, 80))
}
function Invoke-Cue([string]$kind, [string]$key) {
  if ($script:SelfTesting -or -not (Test-On 'sounds') -or $script:Fullscreen) { return }
  if ($script:SoundKeys.ContainsKey($key)) { return }
  $script:SoundKeys[$key] = $true
  if (([datetime]::UtcNow - $script:LastSound).TotalSeconds -lt 20) { return }
  if (-not $script:ToneCache.ContainsKey($kind)) { $script:ToneCache[$kind] = New-ToneBytes $Tones[$kind] }
  $script:Player = [System.Media.SoundPlayer]::new([IO.MemoryStream]::new([byte[]]$script:ToneCache[$kind]))
  $script:Player.Play()
  $script:LastSound = [datetime]::UtcNow
  Write-OrbLog "sound $kind"
}

# ---------- panel charts (spec 17.11) ----------
$script:ChartKey = ''
function Get-HistoryPoints([string]$window, [int]$col) {
  # [t_ms, pct] from Observatory's history plus the orb's own samples.
  $pts = New-Object System.Collections.ArrayList
  $h = $sync.History
  if ($h -and $h.ContainsKey($window)) { foreach ($p in $h[$window]) { [void]$pts.Add(@($p[0], $p[1])) } }
  foreach ($s in $script:Samples) { if ($s[$col] -ge 0) { [void]$pts.Add(@($s[0], $s[$col])) } }
  @($pts | Sort-Object { $_[0] })
}
function Update-Charts {
  $on = Test-On 'panelCharts'
  $ui.Chart5.Visibility = if ($on) { 'Visible' } else { 'Collapsed' }
  $ui.Bars.Visibility = $ui.Chart5.Visibility
  if (-not $on -or $ui.Panel.Visibility -ne 'Visible' -or $state.panelTab -ne 'readings') { return }
  $R = $script:R
  $five = $R.five
  $key = '{0}|{1}|{2}|{3}' -f [int]([datetime]::UtcNow.Ticks / 300000000), $(if ($five) { $five.used } else { -1 }), $state.look, $script:Samples.Count
  if ($key -eq $script:ChartKey) { return }
  $script:ChartKey = $key
  $W = 404.0; $H = 64.0; $top = 8.0; $bot = 14.0; $ph = $H - $top - $bot
  $c = $ui.Chart5; $c.Children.Clear()
  $bgR = [Windows.Shapes.Rectangle]::new(); $bgR.Width = $W; $bgR.Height = $ph + 4; $bgR.Fill = Get-Brush '#FFFFFF' 0.04; $bgR.RadiusX = 3; $bgR.RadiusY = 3
  [Windows.Controls.Canvas]::SetTop($bgR, $top - 2); [void]$c.Children.Add($bgR)
  $muted = Get-Brush '#8A93A0'
  if (-not $five -or -not $five.reset) { [void]$c.Children.Add((New-Text 'no 5-hour reading yet' 9.5 $muted 4 20)); }
  else {
    $end = $five.reset; $start = $end.AddHours(-5)
    $t0 = [double]([DateTimeOffset]::new($start).ToUnixTimeMilliseconds()); $t1 = [double]([DateTimeOffset]::new($end).ToUnixTimeMilliseconds())
    $X = { param($t) $W * ([Math]::Max(0, [Math]::Min(1, ($t - $t0) / ($t1 - $t0)))) }
    $Y = { param($p) $top + $ph * (1 - [Math]::Max(0, [Math]::Min(100, $p)) / 100) }
    # even pace
    $ev = New-PathShape ([string]::Format($Inv, 'M 0,{0} L {1},{2}', (& $Y 0), $W, (& $Y 100))) $null (Get-Brush '#FFFFFF' 0.28) 1
    $ev.StrokeDashArray = [Windows.Media.DoubleCollection]::Parse('4 3'); [void]$c.Children.Add($ev)
    [void]$c.Children.Add((New-Text 'even pace' 8.5 $muted ($W - 60) (& $Y 80)))
    $col = Get-Brush $Dark[$five.level]
    $pts = @(Get-HistoryPoints '5-hour' 1 | Where-Object { $_[0] -ge $t0 -and $_[0] -le $t1 })
    $nowMs = [double]([DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds())
    $sb = New-Object System.Text.StringBuilder
    $first = $true
    foreach ($p in $pts) { [void]$sb.Append([string]::Format($Inv, '{0} {1},{2} ', $(if ($first) { 'M' } else { 'L' }), (& $X $p[0]), (& $Y $p[1]))); $first = $false }
    [void]$sb.Append([string]::Format($Inv, '{0} {1},{2}', $(if ($first) { 'M' } else { 'L' }), (& $X $nowMs), (& $Y $five.used)))
    if (-not $first) { [void]$c.Children.Add((New-PathShape $sb.ToString() $null $col 1.6)) }
    $nx = & $X $nowMs; $ny = & $Y $five.used
    [void]$c.Children.Add((New-Circle $nx $ny 2.6 $col))
    [void]$c.Children.Add((New-Text ('now {0}%' -f [int]$five.used) 8.5 (Get-Brush '#B8C0CC') ([Math]::Min($W - 50, $nx + 4)) ([Math]::Min($H - 26, $ny + 2))))
    if ($five.eta -and $five.eta -lt $end -and $five.used -lt 100) {
      $ex = & $X ([double]([DateTimeOffset]::new($five.eta).ToUnixTimeMilliseconds()))
      $pr = New-PathShape ([string]::Format($Inv, 'M {0},{1} L {2},{3}', $nx, $ny, $ex, (& $Y 100))) $null (Get-Brush $Dark[$five.level] 0.8) 1.2
      $pr.StrokeDashArray = [Windows.Media.DoubleCollection]::Parse('1 2'); [void]$c.Children.Add($pr)
      [void]$c.Children.Add((New-Text ('runs out ~{0}' -f $five.eta.ToLocalTime().ToString('h:mm', $Inv)) 8.5 (Get-Brush '#B8C0CC') ([Math]::Min($W - 70, $ex - 30)) 0))
    }
    [void]$c.Children.Add((New-Text $start.ToLocalTime().ToString('h:mm tt', $Inv) 8 $muted 0 ($H - 11)))
    [void]$c.Children.Add((New-Text $end.ToLocalTime().ToString('h:mm tt', $Inv) 8 $muted ($W - 42) ($H - 11)))
  }
  # Seven daily bars: each local day's peak 5-hour %.
  $b = $ui.Bars; $b.Children.Clear()
  $peaks = @{}
  foreach ($p in (Get-HistoryPoints '5-hour' 1)) {
    $d = [DateTimeOffset]::FromUnixTimeMilliseconds([long]$p[0]).LocalDateTime.ToString('yyyy-MM-dd')
    if (-not $peaks.ContainsKey($d) -or $peaks[$d] -lt $p[1]) { $peaks[$d] = $p[1] }
  }
  if ($five) { $td = (Get-Date).ToString('yyyy-MM-dd'); if (-not $peaks.ContainsKey($td) -or $peaks[$td] -lt $five.used) { $peaks[$td] = $five.used } }
  $bw = 50.0; $gap = 9.0; $maxH = 26.0
  for ($i = 0; $i -lt 7; $i++) {
    $day = (Get-Date).Date.AddDays($i - 6)
    $dk = $day.ToString('yyyy-MM-dd')
    $x = $i * ($bw + $gap)
    $track = [Windows.Shapes.Rectangle]::new(); $track.Width = $bw; $track.Height = $maxH; $track.Fill = Get-Brush '#FFFFFF' 0.05
    [Windows.Controls.Canvas]::SetLeft($track, $x); [void]$b.Children.Add($track)
    $lab = $day.ToString('ddd', $Inv) + ' '
    if ($peaks.ContainsKey($dk)) {
      $v = [double]$peaks[$dk]
      $hex = if ($v -ge 90) { $Dark.serious } elseif ($v -ge 70) { $Dark.warn } else { $Dark.good }
      $r = [Windows.Shapes.Rectangle]::new(); $r.Width = $bw; $r.Height = [Math]::Max(2, $maxH * [Math]::Min(100, $v) / 100)
      $r.Fill = Get-Brush $hex $(if ($i -eq 6) { 1.0 } else { 0.72 })
      [Windows.Controls.Canvas]::SetLeft($r, $x); [Windows.Controls.Canvas]::SetTop($r, $maxH - $r.Height); [void]$b.Children.Add($r)
      $lab += '{0}%' -f [int]$v
    } else { $lab += '-' }
    [void]$b.Children.Add((New-Text $lab 8.5 $(if ($i -eq 6) { Get-Brush '#F5F7FA' } else { $muted }) ($x + 4) ($maxH + 3)))
  }
}

# ---------- Switches tab (spec 5.2) ----------
$script:SwKey = ''
function New-Chip([string]$text, [bool]$on, [scriptblock]$click, $tag, [bool]$bad = $false) {
  $bd = [Windows.Controls.Border]::new(); $bd.CornerRadius = [Windows.CornerRadius]::new(10); $bd.Padding = [Windows.Thickness]::new(9, 2, 9, 3)
  $bd.Margin = [Windows.Thickness]::new(0, 0, 6, 6); $bd.BorderThickness = [Windows.Thickness]::new(1); $bd.Cursor = 'Hand'; $bd.Tag = $tag
  $tb = [Windows.Controls.TextBlock]::new(); $tb.Text = $text; $tb.FontSize = 10.5
  if ($on) { $bd.Background = Get-Brush '#E8ECF2'; $bd.BorderBrush = Get-Brush '#E8ECF2'; $tb.Foreground = Get-Brush '#1D2128' }
  else { $bd.Background = Get-Brush '#FFFFFF' 0.01; $bd.BorderBrush = Get-Brush '#5A6270'; $tb.Foreground = Get-Brush '#B8C0CC' }
  if ($bad) { $bd.BorderBrush = Get-Brush $Dark.serious }
  $bd.Child = $tb
  $bd.Add_MouseLeftButtonUp($click)
  $bd
}
function New-Head([string]$text) {
  $t = [Windows.Controls.TextBlock]::new(); $t.Text = $text; $t.FontSize = 9.5; $t.Foreground = Get-Brush '#8A93A0'; $t.Margin = [Windows.Thickness]::new(0, 4, 0, 4)
  $t
}
function New-LookThumb([string]$id) {
  $L = $Looks[$id]
  $sp = [Windows.Controls.StackPanel]::new(); $sp.Margin = [Windows.Thickness]::new(0, 0, 10, 0); $sp.Cursor = 'Hand'; $sp.Tag = $id; $sp.Background = Get-Brush '#FFFFFF' 0.01
  $g = [Windows.Controls.Grid]::new(); $g.Width = 44; $g.Height = 44
  $body = [Windows.Shapes.Ellipse]::new(); $body.Width = 34; $body.Height = 34
  $rg = [Windows.Media.RadialGradientBrush]::new((Get-Color $L.body[0]), (Get-Color $L.body[1])); $rg.GradientOrigin = [Windows.Point]::new($L.centre[0], $L.centre[1]); $body.Fill = $rg
  $body.Stroke = Get-Brush $L.edge[0] $L.edge[1]
  [void]$g.Children.Add($body)
  $cv = [Windows.Controls.Canvas]::new(); $cv.Width = 44; $cv.Height = 44
  $arc = New-PathShape 'M 22,9 A 13,13 0 0 1 35,22 A 13,13 0 0 1 28,33.5' $null (Get-Brush $L.pal.warn) 2.5
  if ($L.dash) { $arc.StrokeDashArray = [Windows.Media.DoubleCollection]::Parse('1 0.5') }
  [void]$cv.Children.Add($arc)
  [void]$g.Children.Add($cv)
  $num = [Windows.Controls.TextBlock]::new(); $num.Text = '44%'; $num.FontSize = 8; $num.FontWeight = 'SemiBold'; $num.Foreground = Get-Brush $L.text
  $num.FontFamily = [Windows.Media.FontFamily]::new($L.font); $num.HorizontalAlignment = 'Center'; $num.VerticalAlignment = 'Center'
  [void]$g.Children.Add($num)
  if ($state.look -eq $id) { $sel = [Windows.Shapes.Ellipse]::new(); $sel.Width = 43; $sel.Height = 43; $sel.Stroke = Get-Brush '#FFFFFF'; $sel.StrokeThickness = 1.5; [void]$g.Children.Add($sel) }
  [void]$sp.Children.Add($g)
  $lab = [Windows.Controls.TextBlock]::new(); $lab.Text = ($LookNames[$id] -replace ' \(light\)', ''); $lab.FontSize = 9.5; $lab.HorizontalAlignment = 'Center'
  $lab.Foreground = if ($state.look -eq $id) { Get-Brush '#F5F7FA' } else { Get-Brush '#8A93A0' }
  [void]$sp.Children.Add($lab)
  $sp.Add_MouseLeftButtonUp({ param($s, $e) $state.look = [string]$s.Tag; Invoke-Change "look=$($state.look)"; Show-Label $LookNames[$state.look] })
  $sp
}
function Update-SwitchTab([switch]$Force) {
  if ($ui.PageSw.Visibility -ne 'Visible' -and -not $Force) { return }
  $feats = ($FeatureIds | ForEach-Object { '{0}{1}{2}' -f [int](Test-Feat $_), [int]$script:EffectOff.ContainsKey($_), [int]$script:Trimmed.ContainsKey($_) }) -join ''
  $key = '{0}|{1}|{2}|{3}|{4}|{5}' -f $state.look, $feats, $state.centre, $state.scale, $state.edgeMode, $checks.desktopWeatherBlocked
  if ($key -eq $script:SwKey -and -not $Force) { return }
  $script:SwKey = $key
  $p = $ui.PageSw; $p.Children.Clear()
  [void]$p.Children.Add((New-Head 'LOOK'))
  $row = [Windows.Controls.StackPanel]::new(); $row.Orientation = 'Horizontal'
  foreach ($id in $LookIds) { [void]$row.Children.Add((New-LookThumb $id)) }
  [void]$p.Children.Add($row)
  [void]$p.Children.Add((New-Head 'PRESET'))
  $wp = [Windows.Controls.WrapPanel]::new()
  $cur = Get-PresetName
  foreach ($pid2 in $PresetIds) { [void]$wp.Children.Add((New-Chip $PresetNames[$pid2] ($cur -eq $pid2) { param($s, $e) $state.features = Get-Preset ([string]$s.Tag); Invoke-Change "preset=$($s.Tag)" } $pid2)) }
  [void]$p.Children.Add($wp)
  foreach ($g in @('Orb', 'Chats', 'Effects', 'Behaviour')) {
    [void]$p.Children.Add((New-Head $g.ToUpperInvariant()))
    $wp = [Windows.Controls.WrapPanel]::new()
    foreach ($fd in ($FeatureDefs | Where-Object { $_[2] -eq $g })) {
      $id = $fd[0]
      if ($id -eq 'desktopWeather' -and $checks.desktopWeatherBlocked) { continue }
      $text = $fd[1] -replace ' \(.*\)$', ''
      $bad = $script:EffectOff.ContainsKey($id)
      if ($bad) { $text += ' (off after an error)' } elseif ($script:Trimmed.ContainsKey($id)) { $text += ' (paused to save CPU)' }
      [void]$wp.Children.Add((New-Chip $text (Test-Feat $id) { param($s, $e) $k = [string]$s.Tag; $state.features[$k] = -not (Test-Feat $k); Invoke-Change ('{0}={1}' -f $k, $state.features[$k]) } $id $bad))
      if ($id -eq 'edgeGlow') { [void]$wp.Children.Add((New-Chip ('Edge glow: ' + $(if ($state.edgeMode -eq 'always') { 'always' } else { 'on changes' })) $false { $state.edgeMode = if ($state.edgeMode -eq 'always') { 'changes' } else { 'always' }; Invoke-Change "edgeMode=$($state.edgeMode)" } 'edgeMode')) }
    }
    [void]$p.Children.Add($wp)
  }
  $foot = [Windows.Controls.WrapPanel]::new(); $foot.Margin = [Windows.Thickness]::new(0, 2, 0, 0)
  $add = {
    param($text, $on, $click, $tag)
    $t = [Windows.Controls.TextBlock]::new(); $t.Text = $text; $t.FontSize = 10; $t.Margin = [Windows.Thickness]::new(0, 0, 6, 0); $t.Tag = $tag
    $t.Foreground = if ($on) { Get-Brush '#F5F7FA' } else { Get-Brush '#8A93A0' }
    if ($on) { $t.FontWeight = 'SemiBold' }
    if ($click) { $t.Cursor = 'Hand'; $t.Add_MouseLeftButtonUp($click) }
    [void]$foot.Children.Add($t)
  }
  & $add 'Centre shows:' $false $null $null
  foreach ($cid in $CentreIds) { & $add $CentreNames[$cid] ($state.centre -eq $cid) { param($s, $e) $state.centre = [string]$s.Tag; Invoke-Change "centre=$($state.centre)" } $cid }
  & $add '|  Size:' $false $null $null
  foreach ($sz in @(@('S', 0.8), @('M', 1.0), @('L', 1.3))) { & $add $sz[0] ([double]$state.scale -eq $sz[1]) { param($s, $e) $state.scale = [double]$s.Tag; Invoke-Change "size=$($s.Tag)" } $sz[1] }
  [void]$p.Children.Add($foot)
}

# ---------- reliability: governor, full-screen, battery (spec 18) ----------
$script:CpuLast = $null; $script:CpuHigh = 0; $script:GovStep = 0
function Test-Governor {
  $p = Get-Process -Id $PID
  $now = [datetime]::UtcNow
  if ($script:CpuLast) {
    $script:CpuPct = ($p.TotalProcessorTime - $script:CpuLast[1]).TotalSeconds / ($now - $script:CpuLast[0]).TotalSeconds * 100
  }
  $script:CpuLast = @($now, $p.TotalProcessorTime)
  if ($script:CpuPct -gt 4) { $script:CpuHigh++ } else { $script:CpuHigh = 0 }
  if ($script:CpuHigh -ge 3 -and $script:GovStep -lt 4) {
    $script:CpuHigh = 0; $script:GovStep++
    switch ($script:GovStep) {
      1 { $script:Trimmed['desktopWeather'] = $true; $what = 'desktopWeather off' }
      2 { $script:Trimmed['outside'] = $true; $what = 'outside off' }
      3 { $script:FrameRate = 12; $what = 'ambient frame rate 12' }
      4 { $script:Trimmed['ambient'] = $true; $what = 'ambient off' }
    }
    Write-OrbLog ('governor step {0}: {1} (cpu {2:0.0}%)' -f $script:GovStep, $what, $script:CpuPct)
    $script:SceneKey = ''; $script:WeatherKey = ''; $script:OutsideKey = ''; $script:WispKey = ''; $script:DesktopKey = ''; $script:DotKey = ''
    Update-SwitchTab
  }
}
function Test-Fullscreen {
  $qs = 0
  try { [void][PaceOrb.Win]::SHQueryUserNotificationState([ref]$qs) } catch { return }
  $fs = @(2, 3, 4) -contains $qs
  if ($fs -eq $script:Fullscreen) { return }
  $script:Fullscreen = $fs
  if ($fs) {
    foreach ($n in @($script:Layers.Keys)) { $script:Layers[$n].win.Hide() }
    if (Test-Feat 'hideInFullscreen') { Hide-All "hidden(fullscreen) state=$qs" } else { Write-OrbLog "fullscreen state=${qs}: layers hidden" }
  } else {
    if ((Get-Date) -ge $script:HideUntil) { Show-All 'shown-after-fullscreen' }
  }
}
function Test-Battery {
  $b = $false
  try { $b = [System.Windows.Forms.SystemInformation]::PowerStatus.PowerLineStatus -eq [System.Windows.Forms.PowerLineStatus]::Offline } catch {}
  if ($b -ne $script:OnBattery) {
    $script:OnBattery = $b
    Write-OrbLog $(if ($b) { 'on battery: outside, desktop weather and big moments paused' } else { 'on mains power: effects resumed' })
    $script:OutsideKey = ''; $script:DesktopKey = ''
  }
}

# ---------- containment cleanup (spec 18.2) ----------
function Reset-Effect([string]$id) {
  $l = $script:Layers['aura']
  switch ($id) {
    'aura'           { if ($l) { $l.halo.Visibility = 'Collapsed'; $l.pings.Children.Clear() } }
    'outside'        { if ($l) { $l.outside.Children.Clear() } }
    'companion'      { if ($l) { $l.wispHolder.Children.Clear() } }
    'visitors'       { if ($l) { $l.visit.Children.Clear() } }
    'edgeGlow'       { Close-Edges }
    'desktopWeather' { Close-Layer 'desktop' }
    'bigMoments'     { Close-Layer 'moment' }
    'panelCharts'    { $ui.Chart5.Visibility = 'Collapsed'; $ui.Bars.Visibility = 'Collapsed' }
    'weather'        { $ui.Weather.Children.Clear() }
    'scene'          { $ui.Scene.Children.Clear() }
    'daySky'         { $ui.Tint.Opacity = 0 }
  }
  Update-SwitchTab
}

# ---------- the effects pass, after every redraw ----------
function Update-Effects {
  $R = $script:R
  if (-not $R -or -not $R.ContainsKey('now')) { return }
  $visible = $win.IsVisible -or $script:SelfTesting
  $L = Get-LookDef
  if ($visible) {
    $stage = 0; $t = [int]$state.turns.count
    if ($t -ge 20) { $stage = 4 } elseif ($t -ge 10) { $stage = 3 } elseif ($t -ge 4) { $stage = 2 } elseif ($t -ge 1) { $stage = 1 }
    $sceneFill = if ($R.fullest) { $R.fullest.fill } else { 0.0 }
    Invoke-Effect 'scene' { Update-Scene $sceneFill $stage $R.weather }
    Invoke-Effect 'weather' { Update-WeatherInside $R.weather ([bool]($R.five -and $R.five.underPace)) }
    Invoke-Effect 'daySky' { Update-DayTint }
    Clear-OldFx; Clear-AuraFx
  }
  # One-off events from this redraw.
  foreach ($e in $R.fx) {
    switch ($e.kind) {
      'finished' {
        $script:LastFinishedAt = [datetime]::UtcNow
        Invoke-Effect 'chatStates' { if ((Test-Feat 'chatStates') -and $script:DotPos.ContainsKey($e.prefix)) { $p = Get-Pt $RM $script:DotPos[$e.prefix]; Start-Spark $p[0] $p[1] $L.pal.good } }
        Invoke-Effect 'ambient' { Start-ShootingStar }
        Invoke-Effect 'aura' { Start-Ping $L.pal.calm }
        Invoke-Effect 'sounds' { Invoke-Cue 'finished' $e.key }
      }
      'needs' {
        Invoke-Effect 'aura' { Start-Ping '#FFFFFF' }
        Invoke-Effect 'edgeGlow' { Invoke-EdgeEvent 'needs' '' }
        Invoke-Effect 'sounds' { if (Test-Feat 'chatStates') { Invoke-Cue 'needs' $e.key } }
      }
      'level' {
        Invoke-Effect 'aura' { Start-Ping $L.pal[$e.level] }
        if ($e.worse) {
          Invoke-Effect 'edgeGlow' { Invoke-EdgeEvent 'level' $e.level }
          Invoke-Effect 'sounds' { if ($e.level -ne 'good') { Invoke-Cue $e.level $e.key } }
        }
      }
      'reset' {
        Invoke-Effect 'celebrate' { Start-Celebration }
        Invoke-Effect 'weather' { if (Test-On 'weather') { Start-ResetBeat } }
        Invoke-Effect 'aura' { Start-Ping $L.pal.good }
        Invoke-Effect 'edgeGlow' { Invoke-EdgeEvent 'reset' '' }
        $script:BigDone = $false
        Invoke-Effect 'bigMoments' { $script:BigDone = [bool](Start-BigMoment) }
        if (-not $script:BigDone) { Invoke-Effect 'visitors' { Start-Visitor 'reset' } }
        Invoke-Effect 'sounds' { Invoke-Cue 'reset' $e.key }
      }
      'compact' { Invoke-Effect 'visitors' { Start-Visitor 'compaction' } }
      'turns' {
        $hit = $null
        foreach ($m in @(1, 10, 25, 50)) { if ($e.from -lt $m -and $e.count -ge $m) { $hit = $m } }
        if ($hit) { Invoke-Effect 'visitors' { Start-Visitor $(if ($hit -eq 1) { 'first finished chat today' } else { "$hit turns today" }) } }
      }
    }
  }
  if (-not $visible) { return }
  # Steady layers.
  if (Test-AuraNeeded) {
    Invoke-Effect 'aura' { Update-Halo }
    Invoke-Effect 'outside' { Update-Outside }
    Invoke-Effect 'companion' { Update-Companion }
    $al = $script:Layers['aura']; if ($al -and -not $al.win.IsVisible -and -not $script:Fullscreen) { $al.win.Show(); Set-LayerOrder }
  } elseif ($script:Layers['aura'] -and [datetime]::UtcNow -gt $script:LabelUntil) { Close-Layer 'aura'; $script:OutsideKey = ''; $script:WispKey = '' }
  Invoke-Effect 'edgeGlow' { Update-Edges }
  Invoke-Effect 'desktopWeather' { Update-DesktopWeather }
  Invoke-Effect 'panelCharts' { Update-Charts }
}

# ---------- self-test (spec 12.1) ----------
function Invoke-SelfTest {
  $script:OutDir = Join-Path $script:LogDir 'pace-orb-shots\selftest'
  New-Item -ItemType Directory -Force -Path $script:OutDir | Out-Null
  $script:Fails = 0; $script:Steps = 0
  $script:TestLog = New-Object System.Collections.ArrayList
  $script:SelfTesting = $true
  $script:BreakOnce = $null
  $sync.History = @{ '5-hour' = @(); 'weekly' = @() }
  # Fake history: a week of daily peaks, and a climb inside the current 5-hour window.
  $pk = @(62, 100, 18, 0, 74, 91)
  $hist = New-Object System.Collections.ArrayList
  for ($i = 0; $i -lt 6; $i++) { $d = (Get-Date).Date.AddDays($i - 6).AddHours(14); [void]$hist.Add(@([double]([DateTimeOffset]::new($d).ToUnixTimeMilliseconds()), [double]$pk[$i])) }
  $nowMs = [double]([DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds())
  foreach ($k in 0..8) { [void]$hist.Add(@(($nowMs - (78 - $k * 9) * 60000), [double](2 + $k * $k * 0.5))) }
  $sync.History['5-hour'] = @($hist)

  $script:Cases = [ordered]@{
    calm    = { New-Data (New-Win '5-hour' 12 241) (New-Win 'weekly' 8 9100) }
    ahead   = { New-Data (New-Win '5-hour' 44 222 $true 125) (New-Win 'weekly' 33 232) }
    nearly  = { New-Data (New-Win '5-hour' 92 88 $true 30) (New-Win 'weekly' 52 4000) }
    usedup  = { New-Data (New-Win '5-hour' 100 120) (New-Win 'weekly' 55 3800) }
    old     = { New-Data (New-Win '5-hour' 44 222) (New-Win 'weekly' 33 232) $true }
    nodata  = { $null }
  }
  $script:ChatSets = [ordered]@{
    none  = { @{ chats = @(); events = @() } }
    mixed = { @{ chats = @((New-Chat 'aaaa0001' 'Mellow My Man' 172000 200000 'reported' 30), (New-Chat 'aaaa0002' 'stacks-attacks' 122000 200000 'reported' 4), (New-Chat 'aaaa0003' 'Templar TV' 44000 200000 'unknown' 1800))
                 events = @(@{ id = 'e1'; name = 'PermissionRequest'; at = [datetime]::UtcNow.AddSeconds(-10); text = 'Mellow My Man - session aaaa0001 - Claude needs your permission to use PowerShell'; prefix = 'aaaa0001' }) } }
    eight = { $list = @(); $fills = @(0.05, 0.18, 0.3, 0.42, 0.55, 0.66, 0.78, 0.9)
              for ($k = 0; $k -lt 8; $k++) { $list += , (New-Chat ('bbbb000' + $k) ('Chat ' + ($k + 1)) (200000 * $fills[$k]) 200000 'reported' (60 * $k)) }
              @{ chats = $list; events = @() } }
    working = { @{ chats = @((New-Chat 'cccc0001' 'Working chat' 90000 200000 'reported' 3), (New-Chat 'cccc0002' 'Second' 40000 200000 'reported' 2)); events = @() } }
  }

  $state.features = Get-Preset 'calm'; $state.scale = 1.0; $state.expanded = $false; $state.centre = 'five'
  $state.turns = @{ date = (Get-Date).ToString('yyyy-MM-dd'); count = 2; lastAt = [datetime]::UtcNow.ToString('o') }
  Set-ScaleFromState
  $state.left = -4000; $state.top = 0
  $win.Add_ContentRendered({ Invoke-SelfTestSteps })
  [void]$win.Show()
  Set-Placement
  [Windows.Threading.Dispatcher]::Run() | Out-Null
  $script:TestLog -join [Environment]::NewLine
}
function Step([string]$name, [scriptblock]$body) {
  $script:Steps++
  try { & $body; [void]$script:TestLog.Add("ok   $name") }
  catch { $script:Fails++; [void]$script:TestLog.Add("FAIL $name : $($_.Exception.Message) @ $($_.InvocationInfo.ScriptLineNumber)"); Write-OrbLog "selftest FAIL $name : $($_.Exception.Message) @ $($_.InvocationInfo.ScriptLineNumber)" }
}
function New-Win([string]$id, [double]$used, [double]$resetMin, [bool]$hits = $false, $etaMin = $null) {
  $pace = $null
  if ($hits) { $pace = [pscustomobject]@{ hitsBeforeReset = $true; etaMs = [double]$etaMin * 60000 } }
  [pscustomobject]@{ id = $id; label = $(if ($id -eq 'weekly-fable') { 'Weekly (Fable)' } else { $id }); usedPct = $used; resetsAt = [datetime]::UtcNow.AddMinutes($resetMin).ToString('o'); pace = $pace }
}
function New-Data($five, $seven, [bool]$stale = $false) {
  [pscustomobject]@{ id = 'claude'; observedAt = [datetime]::UtcNow.ToString('o'); stale = $stale; windows = @($five, $seven, (New-Win 'weekly-fable' 32 3000)) }
}
function New-Chat([string]$prefix, [string]$title, $tokens, [double]$window, [string]$src, [double]$agoSec) {
  @{ id = $prefix + '-0000'; prefix = $prefix; title = $title; tokens = $tokens; window = $window; windowSrc = $src; compacted = $false; lastWrite = [datetime]::UtcNow.AddSeconds(-$agoSec) }
}
function Set-Case($dataBlock, $chatBlock) {
  $c = & $chatBlock
  $data = & $dataBlock
  $script:Src = @{ Data = $data; Error = $(if ($null -eq $data) { 'self-test: no data' } else { $null }); FetchedAt = [datetime]::UtcNow; Note = $null
                   Chats = $c.chats; ChatsError = $null; ChatsAt = [datetime]::UtcNow; Events = $c.events; EventsError = $null; EventsAt = [datetime]::UtcNow }
  $script:PrevLevels = @{}; $script:PrevReset = $null; $script:SeenEvents = $null; $script:PrevNeeds = @{}
  $script:SceneKey = ''; $script:DotKey = ''; $script:ChatRowsKey = ''; $script:WeatherKey = ''; $script:TintKey = ''; $script:OutsideKey = ''; $script:WispKey = ''; $script:ChartKey = ''
  $script:BigShown = $null
  Update-Orb
  Update-Effects
}
function Save-Bitmap($bmp, [string]$name) {
  $enc = [Windows.Media.Imaging.PngBitmapEncoder]::new()
  $enc.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($bmp))
  $fs = [IO.File]::Create((Join-Path $script:OutDir ($name + '.png')))
  try { $enc.Save($fs) } finally { $fs.Dispose() }
}
function Get-Render($el, [double]$w, [double]$h) {
  $rtb = [Windows.Media.Imaging.RenderTargetBitmap]::new([int][Math]::Ceiling($w * 2), [int][Math]::Ceiling($h * 2), 192, 192, [Windows.Media.PixelFormats]::Pbgra32)
  $rtb.Render($el); $rtb
}
function Save-Render([string]$name) {
  $win.UpdateLayout()
  $el = $ui.Root
  $w = $el.ActualWidth; $h = $el.ActualHeight
  $img = Get-Render $el $w $h
  $pad = 10
  $dv = [Windows.Media.DrawingVisual]::new(); $dc = $dv.RenderOpen()
  $bg = if ((Get-LookDef).light) { Get-Brush '#CFD5DD' } else { Get-Brush '#232832' }
  $dc.DrawRectangle($bg, $null, [Windows.Rect]::new(0, 0, $w + 2 * $pad, $h + 2 * $pad))
  $dc.DrawImage($img, [Windows.Rect]::new($pad, $pad, $w, $h))
  $dc.Close()
  Save-Bitmap (Get-Render $dv ($w + 2 * $pad) ($h + 2 * $pad)) $name
}
function Save-AuraRender([string]$name) {
  $win.UpdateLayout()
  $l = Get-Aura
  $l.win.UpdateLayout()
  $aimg = Get-Render $l.root 288 288
  $oimg = Get-Render $ui.Orb 96 96
  $dv = [Windows.Media.DrawingVisual]::new(); $dc = $dv.RenderOpen()
  $bg = if ((Get-LookDef).light) { Get-Brush '#B9C0C9' } else { Get-Brush '#171B22' }
  $dc.DrawRectangle($bg, $null, [Windows.Rect]::new(0, 0, 288, 288))
  $dc.DrawImage($aimg, [Windows.Rect]::new(0, 0, 288, 288))
  $dc.DrawImage($oimg, [Windows.Rect]::new(96, 96, 96, 96))
  $dc.Close()
  Save-Bitmap (Get-Render $dv 288 288) $name
}
function Save-EdgeRender([string]$name, [string]$mode) {
  # A small desk (380 x 214) with the four strips at half thickness, in one of three states.
  $W = 380.0; $H = 214.0; $t = 14.0
  $desk = [Windows.Controls.Canvas]::new(); $desk.Width = $W; $desk.Height = $H; $desk.Background = Get-Brush '#1E3048'
  $win2 = [Windows.Shapes.Rectangle]::new(); $win2.Width = 200; $win2.Height = 120; $win2.Fill = Get-Brush '#F2F4F7'; $win2.RadiusX = 4; $win2.RadiusY = 4
  [Windows.Controls.Canvas]::SetLeft($win2, 34); [Windows.Controls.Canvas]::SetTop($win2, 26); [void]$desk.Children.Add($win2)
  $edges = @()
  foreach ($s in @('top', 'right', 'bottom', 'left')) {
    $vertical = $s -eq 'left' -or $s -eq 'right'
    $e = New-EdgeContent $s $(if ($vertical) { $H } else { $W }) $t
    $e.grid.Width = if ($vertical) { $t } else { $W }; $e.grid.Height = if ($vertical) { $H } else { $t }
    [Windows.Controls.Canvas]::SetLeft($e.grid, $(if ($s -eq 'right') { $W - $t } else { 0 })); [Windows.Controls.Canvas]::SetTop($e.grid, $(if ($s -eq 'bottom') { $H - $t } else { 0 }))
    [void]$desk.Children.Add($e.grid); $edges += , $e
  }
  switch ($mode) {
    'nearly' { Set-EdgeBase $edges $Dark.serious 0.6 }
    'needs'  { Set-EdgeBase $edges $Dark.serious 0; Start-EdgeRunner ($edges | Where-Object { $_.side -eq 'right' }) }
    'reset'  { Set-EdgeBase $edges $Dark.good 0.6 }
  }
  $desk.Measure([Windows.Size]::new($W, $H)); $desk.Arrange([Windows.Rect]::new(0, 0, $W, $H)); $desk.UpdateLayout()
  Save-Bitmap (Get-Render $desk $W $H) $name
}

function Invoke-SelfTestSteps {
  $cases = $script:Cases; $sets = $script:ChatSets
  foreach ($lk in $LookIds) {
    $state.look = $lk; Set-Look
    foreach ($cn in $cases.Keys) {
      foreach ($sn in @('none', 'mixed', 'eight')) {
        Step "$lk-$cn-$sn" { Set-Case $cases[$cn] $sets[$sn]; Save-Render "$lk-$cn-$sn" }
      }
    }
    Step "$lk-panel-readings" { $ui.Panel.Visibility = 'Visible'; Set-Tab 'readings'; Set-Case $cases.ahead $sets.mixed; Save-Render "$lk-panel-readings"; $ui.Panel.Visibility = 'Collapsed' }
    if ($lk -eq 'garden') { foreach ($st in 0..4) { Step "garden-stage$st" { $state.turns.count = @(0, 2, 6, 12, 24)[$st]; Set-Case $cases.calm $sets.none; Save-Render "garden-stage$st" } }; $state.turns.count = 2 }
    # Aura layer with outside and weather, in each pressure.
    $state.features = Get-Preset 'full'
    foreach ($wc in @(@('green', 'calm'), @('amber', 'ahead'), @('coral', 'nearly'), @('usedup', 'usedup'))) {
      Step "$lk-aura-$($wc[0])" { Set-Case $cases[$wc[1]] $sets.working; Save-AuraRender "$lk-aura-$($wc[0])" }
    }
    $state.features = Get-Preset 'calm'
  }
  $state.look = 'glass'; Set-Look
  Step 'panel-switches' { $ui.Panel.Visibility = 'Visible'; Set-Tab 'switches'; Set-Case $cases.ahead $sets.mixed; Save-Render 'panel-switches'; Set-Tab 'readings'; $ui.Panel.Visibility = 'Collapsed' }
  foreach ($id in $FeatureIds) {
    Step "glass-off-$id" { $state.features = Get-Preset 'calm'; $state.features[$id] = $false; Set-Case $cases.ahead $sets.mixed; Save-Render "glass-off-$id" }
  }
  $state.features = Get-Preset 'calm'
  foreach ($cid in $CentreIds) { Step "glass-centre-$cid" { $state.centre = $cid; Set-Case $cases.ahead $sets.mixed; Save-Render "glass-centre-$cid" } }
  $state.centre = 'five'
  # Companion states.
  $state.features = Get-Preset 'full'
  Step 'companion-needs'   { Set-Case $cases.ahead $sets.mixed; Save-AuraRender 'companion-needs' }
  Step 'companion-working' { Set-Case $cases.calm $sets.working; Save-AuraRender 'companion-working' }
  Step 'companion-resting' { Set-Case $cases.calm $sets.none; Save-AuraRender 'companion-resting' }
  Step 'companion-old'     { Set-Case $cases.old $sets.none; Save-AuraRender 'companion-old' }
  # Visitors, one per look.
  foreach ($lk in $LookIds) {
    Step "visitor-$lk" { $state.look = $lk; Set-Look; Set-Case $cases.calm $sets.none; $l = Get-Aura; $l.visit.Children.Clear(); [void]$l.visit.Children.Add((New-VisitorShape $lk)); Save-AuraRender "visitor-$lk"; $l.visit.Children.Clear() }
  }
  $state.look = 'glass'; Set-Look
  # Edge strip states.
  foreach ($m in @('nearly', 'needs', 'reset')) { Step "edge-$m" { Save-EdgeRender "edge-$m" $m } }
  Step 'sound-bytes' { foreach ($k in $Tones.Keys) { $b = New-ToneBytes $Tones[$k]; if ($b.Length -lt 1000) { throw "tone $k too short" } } }
  Step 'moon-phase' { $p = Get-MoonPhase ([datetime]::new(2000, 1, 21, 4, 40, 0, [DateTimeKind]::Utc)); if ([Math]::Abs($p - 0.5) -gt 0.03) { throw "full moon of 2000-01-21 came out as phase $p" } }
  Step 'state-roundtrip' {
    $tmp = Join-Path $env:TEMP 'pace-orb-selftest-state.json'
    ($state | ConvertTo-Json -Depth 4) | Set-Content -Path $tmp -Encoding UTF8
    $back = Get-Content $tmp -Raw | ConvertFrom-Json
    if ($back.look -ne $state.look -or [bool]$back.features.chatDots -ne (Test-Feat 'chatDots')) { throw 'state did not round-trip' }
  }
  Step 'menu-and-tab-agree' {
    $menu.RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.ContextMenu]::OpenedEvent))
    foreach ($k in $featItems.Keys) { if ([bool]$featItems[$k].IsChecked -ne (Test-Feat $k)) { throw "menu shows $k wrong" } }
  }
  if ($Break) {
    # Containment: throw once inside one effect; only that effect goes off, rings keep updating.
    Step "break-$Break" {
      $state.features = Get-Preset 'everything'
      $script:BreakOnce = $Break
      Set-Case $cases.ahead $sets.mixed
      if (-not $script:EffectOff.ContainsKey($Break)) { throw "effect $Break did not switch off" }
      $others = @($script:EffectOff.Keys | Where-Object { $_ -ne $Break })
      if ($others.Count -gt 0) { throw ('other effects went off too: ' + ($others -join ',')) }
      $before = $ui.Big.Text
      Set-Case $cases.nearly $sets.mixed
      if ($ui.Big.Text -eq $before) { throw 'rings and number stopped updating' }
      [void]$script:TestLog.Add("info effect $Break off: $($script:EffectOff[$Break]); number went $before -> $($ui.Big.Text)")
      $script:EffectOff.Remove($Break)
    }
  }
  if (-not $SkipPerf) {
    # Live on screen for 60 s in the heaviest look (snow, 40 flakes), orb only.
    Step 'perf-orb-snow-60s' {
      $script:SelfTesting = $false
      $state.features = Get-Preset 'calm'
      $state.look = 'snow'; Set-Look
      $state.left = $wa.Left + 40; $state.top = $wa.Top + 40; Set-Placement
      Set-Case $cases.calm { @{ chats = @((New-Chat 'dddd0001' 'Full chat' 200000 200000 'reported' 600)); events = @() } }
      $r = Measure-Cpu 60
      [void]$script:TestLog.Add(('info perf orb: cpu {0:0.00}% of one core over 60 s, working set change {1:0.0} MB' -f $r[0], $r[1]))
      if ($r[0] -gt 2.0) { throw ('cpu {0:0.00}% is over the 2% budget' -f $r[0]) }
    }
    Step 'perf-desktop-weather-60s' {
      $state.features = Get-Preset 'everything'
      $script:Trimmed = @{}
      Set-Case $cases.calm { @{ chats = @((New-Chat 'dddd0001' 'Full chat' 200000 200000 'reported' 600)); events = @() } }
      $r = Measure-Cpu 60
      $c2 = @{ desktopWeatherCpu = [Math]::Round($r[0], 2); desktopWeatherBlocked = ($r[0] -gt 5.0); checkedAt = (Get-Date).ToString('s') }
      ($c2 | ConvertTo-Json) | Set-Content -Path $script:ChecksPath -Encoding UTF8
      [void]$script:TestLog.Add(('info perf Everything incl. desktop weather: cpu {0:0.00}% over 60 s; desktop weather {1}' -f $r[0], $(if ($c2.desktopWeatherBlocked) { 'BLOCKED (over 5%)' } else { 'allowed' })))
      Close-Layers
    }
  }
  $summary = 'selftest: {0} steps, {1} failed, images in {2}' -f $script:Steps, $script:Fails, $script:OutDir
  [void]$script:TestLog.Add($summary)
  Write-OrbLog $summary
  $script:TestLog | Set-Content -Path (Join-Path $script:OutDir 'selftest.txt') -Encoding UTF8
  Close-Layers
  $win.Close()
  [Windows.Threading.Dispatcher]::CurrentDispatcher.InvokeShutdown()
}
function Measure-Cpu([int]$sec) {
  $p0 = (Get-Process -Id $PID).TotalProcessorTime; $m0 = (Get-Process -Id $PID).WorkingSet64
  $script:PerfFrame = [Windows.Threading.DispatcherFrame]::new()
  $script:PerfTicks = 0; $script:PerfSec = $sec
  $pt = [Windows.Threading.DispatcherTimer]::new(); $pt.Interval = [TimeSpan]::FromSeconds(1)
  $pt.Add_Tick({ $script:PerfTicks++; try { Update-Orb; Update-Effects } catch {}; if ($script:PerfTicks -ge $script:PerfSec) { $script:PerfFrame.Continue = $false } })
  $pt.Start()
  [Windows.Threading.Dispatcher]::PushFrame($script:PerfFrame)
  $pt.Stop()
  $cpu = ((Get-Process -Id $PID).TotalProcessorTime - $p0).TotalSeconds / $sec * 100
  @($cpu, (((Get-Process -Id $PID).WorkingSet64 - $m0) / 1MB))
}
