<#
  Pace Orb v2: an always-on-top glass orb that shows the Claude plan limits, plus
  switchable extras: context dots for live Code chats, chat states, five looks and
  effect layers around the orb and on the screen edges.

  Rings are plan limits: outer = 7-day, inner = 5-hour. The number = 5-hour % used
  (or 7-day, or the fullest chat: middle click). The small line = time to the reset,
  or "1 asks" when a chat needs you, or "handoff" when a chat is 80% full.
  The white tick on each ring is where an even pace would be now.
  Dots on the rim are live Code chats: how far round = how full its context is.

  Plan limits come from Observatory's /api/limits (http://127.0.0.1:8766).
  Chat events come from Observatory's hook timeline. Chat context comes from the
  local Claude Code transcripts (%USERPROFILE%\.claude\projects), read from the end.

  Left click: panel (Readings and Switches tabs).  Drag: move.  Wheel: next look.
  Middle click: what the centre number shows.  Right-click: every switch.

  Files: pace-orb.ps1 (this: data, orb, menu, guard, self-test), looks.ps1 (the five
  looks and their weather), effects.ps1 (layers around the orb, edges, moments, panel).

  Windows PowerShell 5.1:
    powershell -NoProfile -ExecutionPolicy Bypass -File pace-orb.ps1 -Install    # startup shortcut (guarded) + start now
    powershell -NoProfile -ExecutionPolicy Bypass -File pace-orb.ps1 -Uninstall  # shortcut to Recycle Bin + stop
    powershell -NoProfile -ExecutionPolicy Bypass -File pace-orb.ps1 -Status     # version, look, switches, errors
    powershell -NoProfile -ExecutionPolicy Bypass -File pace-orb.ps1 -SelfTest   # render every look and state to PNGs
    powershell -NoProfile -ExecutionPolicy Bypass -File pace-orb.ps1 -Set "look=snow,sounds=on"
  -Evidence also saves a small screenshot of the orb's corner every 30 minutes for 24 hours.
  These files must stay ASCII-only (5.1 reads a file without a BOM as ANSI).
#>
[CmdletBinding()]
param(
  [switch]$Install,
  [switch]$Uninstall,
  [switch]$Status,
  [switch]$Evidence,
  [switch]$SelfTest,
  [switch]$SkipPerf,
  [string]$Break,
  [switch]$Guard,
  [switch]$Child,
  [switch]$Reloaded,
  [string]$Set,
  [string]$Url = 'http://127.0.0.1:8766/api/limits',
  [string]$ObservatoryExe = 'C:\Templar Archives\Observatory\observatory\app\dist\Observatory.exe'
)

$ErrorActionPreference = 'Stop'
$OrbVersion = '2.0.0'
$script:Self = $MyInvocation.MyCommand.Path
$script:Dir = Split-Path $script:Self
$script:Parts = @($script:Self, (Join-Path $script:Dir 'looks.ps1'), (Join-Path $script:Dir 'effects.ps1'))
$script:StateDir = Join-Path $env:LOCALAPPDATA 'PaceOrb'
$script:StatePath = Join-Path $script:StateDir 'state.json'
$script:SamplesPath = Join-Path $script:StateDir 'samples.json'
$script:ChecksPath = Join-Path $script:StateDir 'checks.json'
$script:LogDir = if (Test-Path 'C:\Templar Archives\logs') { 'C:\Templar Archives\logs' } else { $script:StateDir }
$script:ShortcutPath = Join-Path ([Environment]::GetFolderPath('Startup')) 'Pace Orb.lnk'
$script:Base = $Url -replace '/api/limits.*$', ''
$script:PsExe = Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe'
$Inv = [Globalization.CultureInfo]::InvariantCulture
New-Item -ItemType Directory -Force -Path $script:StateDir | Out-Null

function Get-LogPath { Join-Path $script:LogDir ('pace-orb-{0}.log' -f (Get-Date -Format 'yyyy-MM')) }
function Write-OrbLog([string]$line) {
  try { [IO.File]::AppendAllText((Get-LogPath), ('{0} {1}{2}' -f (Get-Date -Format 's'), $line, [Environment]::NewLine)) } catch {}
}
function Get-OrbProcesses([switch]$Guards) {
  @(Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" -ErrorAction SilentlyContinue |
    Where-Object {
      $_.CommandLine -like '*pace-orb.ps1*' -and $_.ProcessId -ne $PID -and
      $_.CommandLine -notmatch '-(Install|Uninstall|Status|SelfTest|Set)\b' -and
      (($Guards -and $_.CommandLine -match '-Guard\b') -or (-not $Guards -and $_.CommandLine -notmatch '-Guard\b'))
    })
}
function Get-LaunchArgs([switch]$AsGuard, [switch]$AsChild, [switch]$WithEvidence, [switch]$AsReload) {
  $a = "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$script:Self`""
  if ($AsGuard) { $a += ' -Guard' }
  if ($AsChild) { $a += ' -Child' }
  if ($WithEvidence) { $a += ' -Evidence' }
  if ($AsReload) { $a += ' -Reloaded' }
  $a
}

# ---------- switches and saved state ----------
# id, menu text, group
$FeatureDefs = @(
  @('paceTicks',        'Even-pace ticks',                    'Orb'),
  @('countdown',        'Countdown',                          'Orb'),
  @('breathe',          'Breathe on urgency',                 'Orb'),
  @('transitions',      'Smooth changes',                     'Orb'),
  @('daySky',           'Time of day',                        'Orb'),
  @('chatDots',         'Chat dots (context)',                'Chats'),
  @('chatStates',       'Chat states (working, needs you)',   'Chats'),
  @('handoffCue',       'Handoff cue at 80%',                 'Chats'),
  @('companion',        'Companion',                          'Chats'),
  @('ambient',          'Ambient motion',                     'Effects'),
  @('aura',             'Halo and pings',                     'Effects'),
  @('outside',          'Scene outside the orb',              'Effects'),
  @('weather',          'Weather',                            'Effects'),
  @('visitors',         'Visitors',                           'Effects'),
  @('edgeGlow',         'Edge glow',                          'Effects'),
  @('bigMoments',       'Big moments',                        'Effects'),
  @('celebrate',        'Reset celebration',                  'Effects'),
  @('ripple',           'Click ripple',                       'Effects'),
  @('sounds',           'Sound cues',                         'Effects'),
  @('desktopWeather',   'Desktop weather (experimental)',     'Effects'),
  @('panelCharts',      'Charts in the panel',                'Behaviour'),
  @('hideInFullscreen', 'Hide during full-screen apps',       'Behaviour'),
  @('autoReload',       'Reload when the script is updated',  'Behaviour')
)
$FeatureIds = @($FeatureDefs | ForEach-Object { $_[0] })
$FeatureNames = @{}; foreach ($fd in $FeatureDefs) { $FeatureNames[$fd[0]] = $fd[1] }
$LookIds = @('glass', 'snow', 'sky', 'garden', 'terminal')
$LookNames = @{ glass = 'Glass'; snow = 'Snow globe'; sky = 'Night sky'; garden = 'Garden (light)'; terminal = 'Terminal' }
$CentreIds = @('five', 'seven', 'chat')
$CentreNames = @{ five = '5-hour %'; seven = '7-day %'; chat = 'Fullest chat' }
$PresetIds = @('minimal', 'calm', 'full', 'everything')
$PresetNames = @{ minimal = 'Minimal'; calm = 'Calm'; full = 'Full'; everything = 'Everything' }

function Get-Preset([string]$name) {
  $calmOff = @('sounds', 'outside', 'weather', 'companion', 'visitors', 'edgeGlow', 'bigMoments', 'daySky', 'desktopWeather')
  $f = @{}
  foreach ($id in $FeatureIds) {
    $f[$id] = switch ($name) {
      'minimal'    { @('countdown', 'hideInFullscreen', 'autoReload') -contains $id }
      'calm'       { $calmOff -notcontains $id }
      'everything' { $true }
      default      { @('sounds', 'desktopWeather') -notcontains $id }
    }
  }
  $f
}

function Read-State {
  $s = @{ left = $null; top = $null; scale = 1.0; expanded = $false; look = 'glass'; centre = 'five'; edgeMode = 'changes'; panelTab = 'readings'
          features = (Get-Preset 'full'); turns = @{ date = ''; count = 0; lastAt = '' }; evidenceUntil = $null; version = 2 }
  if (Test-Path $script:StatePath) {
    try {
      $j = Get-Content $script:StatePath -Raw | ConvertFrom-Json
      $names = @($j.PSObject.Properties.Name)
      $isV1 = $names -notcontains 'version'
      foreach ($p in $j.PSObject.Properties) {
        switch ($p.Name) {
          'features' { if ($p.Value) { foreach ($q in $p.Value.PSObject.Properties) { if ($FeatureIds -contains $q.Name) { $s.features[$q.Name] = [bool]$q.Value } } } }
          'turns'    { if ($p.Value) { foreach ($q in $p.Value.PSObject.Properties) { $s.turns[$q.Name] = $q.Value } } }
          'version'  { }
          default    { if ($s.ContainsKey($p.Name)) { $s[$p.Name] = $p.Value } }
        }
      }
      # v1's box was 84 units, v2's is 96: keep the orb's centre where the owner put it.
      if ($isV1 -and $null -ne $s.left) {
        $sc = [double]$s.scale; if ($sc -le 0) { $sc = 1.0 }
        $s.left = [double]$s.left - 6 * $sc; $s.top = [double]$s.top - 6 * $sc
      }
    } catch {}
  }
  if ($LookIds -notcontains $s.look) { $s.look = 'glass' }
  if ($CentreIds -notcontains $s.centre) { $s.centre = 'five' }
  if (@('changes', 'always') -notcontains $s.edgeMode) { $s.edgeMode = 'changes' }
  if (@('readings', 'switches') -notcontains $s.panelTab) { $s.panelTab = 'readings' }
  $s.turns.count = [int]$s.turns.count
  $s
}
$script:StateStamp = [datetime]::MinValue
$script:NoSave = $false
function Save-State {
  if ($script:NoSave) { return }
  try {
    ($state | ConvertTo-Json -Depth 4) | Set-Content -Path $script:StatePath -Encoding UTF8
    $script:StateStamp = (Get-Item $script:StatePath).LastWriteTimeUtc
  } catch {}
}
function Read-Checks {
  $c = @{ desktopWeatherBlocked = $false; desktopWeatherCpu = $null }
  if (Test-Path $script:ChecksPath) { try { foreach ($p in (Get-Content $script:ChecksPath -Raw | ConvertFrom-Json).PSObject.Properties) { $c[$p.Name] = $p.Value } } catch {} }
  $c
}

# ---------- install / uninstall / status / set ----------
if ($Status) {
  $st = Read-State
  $orbs = Get-OrbProcesses; $guards = Get-OrbProcesses -Guards
  $log = Get-LogPath
  $last = if (Test-Path $log) { Get-Content $log -Tail 1 } else { 'no log yet' }
  $errs = 0
  if (Test-Path $log) {
    $lines = @(Get-Content $log)
    $start = 0
    for ($i = $lines.Count - 1; $i -ge 0; $i--) { if ($lines[$i] -match ' started') { $start = $i; break } }
    $errs = @($lines[$start..($lines.Count - 1)] | Where-Object { $_ -match 'tick error|effect \S+ off|crash exit' }).Count
  }
  $on = ($FeatureIds | Where-Object { $st.features[$_] }) -join ','
  'Pace Orb {0}: orb {1} running, guard {2} running | startup shortcut: {3} | look: {4} | errors since start: {5}' -f $OrbVersion, $orbs.Count, $guards.Count, (Test-Path $script:ShortcutPath), $st.look, $errs
  "switches on: $on"
  "last log: $last"
  return
}
if ($Uninstall) {
  Add-Type -AssemblyName Microsoft.VisualBasic
  $out = @()
  foreach ($p in Get-OrbProcesses -Guards) { Stop-Process -Id $p.ProcessId -Force; $out += "stopped guard process $($p.ProcessId)" }
  foreach ($p in Get-OrbProcesses) { Stop-Process -Id $p.ProcessId -Force; $out += "stopped orb process $($p.ProcessId)" }
  if (Test-Path $script:ShortcutPath) {
    [Microsoft.VisualBasic.FileIO.FileSystem]::DeleteFile($script:ShortcutPath, 'OnlyErrorDialogs', 'SendToRecycleBin')
    $out += 'startup shortcut sent to the Recycle Bin'
  } else { $out += 'no startup shortcut found' }
  Write-OrbLog 'uninstalled'
  $out -join [Environment]::NewLine
  return
}
if ($Install) {
  $sh = New-Object -ComObject WScript.Shell
  $lnk = $sh.CreateShortcut($script:ShortcutPath)
  $lnk.TargetPath = $script:PsExe
  $lnk.Arguments = Get-LaunchArgs -AsGuard
  $lnk.WorkingDirectory = $script:Dir
  $lnk.WindowStyle = 7
  $lnk.Description = 'Pace Orb: Claude limits, always on top'
  $lnk.Save()
  foreach ($p in @(Get-OrbProcesses -Guards) + @(Get-OrbProcesses)) { Stop-Process -Id $p.ProcessId -Force -ErrorAction SilentlyContinue; Wait-Process -Id $p.ProcessId -Timeout 5 -ErrorAction SilentlyContinue }
  Start-Process -FilePath $script:PsExe -ArgumentList (Get-LaunchArgs -AsGuard -WithEvidence:$Evidence) -WindowStyle Hidden
  Write-OrbLog "installed $OrbVersion (guarded, evidence=$([bool]$Evidence))"
  "Pace Orb $OrbVersion installed. Startup shortcut: $script:ShortcutPath (runs the guard). Started now$(if ($Evidence) { ' with 24 h evidence shots' })."
  return
}
if ($Set) {
  $state = Read-State
  $done = @()
  $sizes = @{ small = 0.8; normal = 1.0; large = 1.3 }
  foreach ($pair in ($Set -split ',')) {
    $kv = $pair -split '=', 2
    if ($kv.Count -ne 2) { $done += "skipped '$pair' (use key=value)"; continue }
    $k = $kv[0].Trim(); $v = $kv[1].Trim().ToLowerInvariant()
    $on = @('on', 'true', '1', 'yes') -contains $v
    $match = $FeatureIds | Where-Object { $_ -ieq $k } | Select-Object -First 1
    if ($match) { $state.features[$match] = $on; $done += "$match=$on" }
    elseif ($k -ieq 'look' -and $LookIds -contains $v) { $state.look = $v; $done += "look=$v" }
    elseif ($k -ieq 'centre' -and $CentreIds -contains $v) { $state.centre = $v; $done += "centre=$v" }
    elseif ($k -ieq 'preset' -and $PresetIds -contains $v) { $state.features = Get-Preset $v; $done += "preset=$v" }
    elseif ($k -ieq 'edgeMode' -and @('changes', 'always') -contains $v) { $state.edgeMode = $v; $done += "edgeMode=$v" }
    elseif ($k -ieq 'size' -and $sizes.ContainsKey($v)) { $state.scale = $sizes[$v]; $done += "size=$v" }
    else { $done += "skipped '$pair' (unknown key or value)" }
  }
  Save-State
  Write-OrbLog ('set ' + ($done -join ' '))
  ($done -join [Environment]::NewLine) + [Environment]::NewLine + 'A running orb picks this up within 2 seconds.'
  return
}

# ---------- guard: restarts the orb if it crashes (spec 18.1) ----------
if ($Guard) {
  $gm = [System.Threading.Mutex]::new($false, 'Local\PaceOrbGuard')
  $gotGuard = $false
  try { $gotGuard = $gm.WaitOne(0) } catch [System.Threading.AbandonedMutexException] { $gotGuard = $true }
  if (-not $gotGuard) { return }
  Write-OrbLog "guard started pid=$PID"
  $crashes = New-Object System.Collections.Generic.List[datetime]
  $first = $true
  while ($true) {
    $argsLine = Get-LaunchArgs -AsChild -WithEvidence:($Evidence -and $first)
    $first = $false
    $p = Start-Process -FilePath $script:PsExe -ArgumentList $argsLine -WindowStyle Hidden -PassThru
    $null = $p.Handle   # 5.1 only reports ExitCode if the handle was opened while it ran
    $p.WaitForExit()
    $code = $p.ExitCode
    if ($code -eq 0) { Write-OrbLog 'guard: orb exited by choice, guard stops'; break }
    if ($code -eq 3) { Write-OrbLog 'guard: reload requested, starting the new version'; continue }
    Write-OrbLog "crash exit=$code"
    $crashes.Add([datetime]::UtcNow)
    $recent = @($crashes | Where-Object { ([datetime]::UtcNow - $_).TotalMinutes -lt 60 })
    if ($recent.Count -ge 5) { Write-OrbLog 'guard: gave up after 5 crashes in one hour'; break }
    Start-Sleep -Seconds 5
  }
  $gm.ReleaseMutex()
  return
}

# ---------- single instance ----------
if (-not $SelfTest) {
  $script:Mutex = [System.Threading.Mutex]::new($false, 'Local\PaceOrb')
  $got = $false
  try { $got = $script:Mutex.WaitOne($(if ($Reloaded -or $Child) { 5000 } else { 0 })) } catch [System.Threading.AbandonedMutexException] { $got = $true }
  if (-not $got) { exit 0 }
}

Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Drawing, System.Windows.Forms
Add-Type -Namespace PaceOrb -Name Win -MemberDefinition @'
[DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h, IntPtr after, int x, int y, int cx, int cy, uint flags);
[DllImport("user32.dll")] public static extern int GetWindowLong(IntPtr h, int index);
[DllImport("user32.dll")] public static extern int SetWindowLong(IntPtr h, int index, int value);
[DllImport("user32.dll")] public static extern IntPtr WindowFromPoint(POINT p);
[DllImport("user32.dll")] public static extern IntPtr GetAncestor(IntPtr h, uint flags);
[DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
[DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
[DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern int GetClassName(IntPtr h, System.Text.StringBuilder s, int max);
[DllImport("shell32.dll")] public static extern int SHQueryUserNotificationState(out int state);
public struct POINT { public int X; public int Y; public POINT(int x, int y) { X = x; Y = y; } }
'@

$Dark  = @{ good = '#0AAC23'; warn = '#FBB315'; serious = '#F18A59'; idle = '#7A8290'; calm = '#DCE3EC' }
$Light = @{ good = '#0A8F1F'; warn = '#B87A00'; serious = '#D2551F'; idle = '#7A8290'; calm = '#3A3F47' }
$Dot = [string][char]0x00B7

# ---------- background reader: limits, chat events, transcripts, history ----------
$sync = [hashtable]::Synchronized(@{
  Url = $Url; Base = $script:Base; Exe = $ObservatoryExe; Data = $null; Error = $null; FetchedAt = $null
  Force = $false; Stop = $false; Fails = 0; Launched = [datetime]::MinValue; Note = $null
  WantChats = $true; WantEvents = $true; WantHistory = $true
  Chats = @(); ChatsError = $null; ChatsAt = $null
  Events = @(); EventsError = $null; EventsAt = $null
  History = $null
})

$fetch = {
  param($sync)
  $Inv = [Globalization.CultureInfo]::InvariantCulture
  $Utc = [Globalization.DateTimeStyles]'AdjustToUniversal,AssumeUniversal'
  function Get-Text([string]$u, [int]$timeout) {
    $req = [System.Net.WebRequest]::Create($u); $req.Timeout = $timeout; $req.Proxy = $null
    $resp = $req.GetResponse()
    try { (New-Object IO.StreamReader($resp.GetResponseStream())).ReadToEnd() } finally { $resp.Close() }
  }
  function First($o, [string[]]$names) { foreach ($n in $names) { $v = $o.$n; if ($null -ne $v -and "$v" -ne '') { return $v } }; $null }
  function Read-Bytes([string]$path, [long]$from, [long]$max) {
    $fs = [IO.FileStream]::new($path, [IO.FileMode]::Open, [IO.FileAccess]::Read, ([IO.FileShare]::ReadWrite -bor [IO.FileShare]::Delete))
    try {
      $len = $fs.Length
      if ($from -lt 0) { $from = [Math]::Max([long]0, $len - $max) }
      $count = [int][Math]::Min($max, $len - $from)
      if ($count -le 0) { return @('', $from) }
      [void]$fs.Seek($from, [IO.SeekOrigin]::Begin)
      $buf = New-Object byte[] $count; $n = 0
      while ($n -lt $count) { $r = $fs.Read($buf, $n, $count - $n); if ($r -le 0) { break }; $n += $r }
      @([Text.Encoding]::UTF8.GetString($buf, 0, $n), $from)
    } finally { $fs.Dispose() }
  }
  function Get-JsonString([string]$line, [string]$key) {
    $m = [regex]::Match($line, '"' + $key + '":"((?:[^"\\]|\\.)*)"')
    if (-not $m.Success) { return $null }
    $m.Groups[1].Value -replace '\\n', ' ' -replace '\\t', ' ' -replace '\\"', '"' -replace '\\\\', '\'
  }
  function Get-Head($path) {
    # Title fallbacks from the start of the file: first real prompt and the folder.
    $h = @{ prompt = $null; cwd = $null; title = $null }
    try {
      $text = (Read-Bytes $path 0 65536)[0]
      foreach ($l in $text.Split("`n")) {
        if (-not $h.cwd) { $c = Get-JsonString $l 'cwd'; if ($c) { $h.cwd = Split-Path $c -Leaf } }
        if (-not $h.title -and $l.Contains('"type":"custom-title"')) { $h.title = Get-JsonString $l 'customTitle' }
        if (-not $h.prompt -and $l.Contains('"type":"user"') -and -not $l.Contains('"isMeta":true') -and -not $l.Contains('"isSidechain":true')) {
          $m = [regex]::Match($l, '"message":\{"role":"user","content":"((?:[^"\\]|\\.)*)"')
          if ($m.Success) {
            $p = $m.Groups[1].Value -replace '\\n', ' ' -replace '\\"', '"' -replace '\\\\', '\'
            $p = ($p -replace '<([a-z-]+)[^>]*>[\s\S]*?</\1>', ' ' -replace '<[^>]+>', ' ' -replace '\s+', ' ').Trim()
            if ($p.Length -gt 0) { $h.prompt = if ($p.Length -gt 28) { $p.Substring(0, 28).TrimEnd() } else { $p } }
          }
        }
        if ($h.cwd -and $h.prompt -and $h.title) { break }
      }
    } catch {}
    $h
  }
  function Get-Tail($path) {
    $r = @{ tokens = $null; maxTokens = 0; window = $null; compacted = $false; title = $null; model = $null }
    $text = (Read-Bytes $path -1 262144)[0]
    $cut = $text.IndexOf("`n")
    if ($text.Length -ge 200000 -and $cut -ge 0) { $text = $text.Substring($cut + 1) }
    $lines = $text.Split("`n")
    for ($i = $lines.Length - 1; $i -ge 0; $i--) {
      $l = $lines[$i]
      if ($l.Length -lt 20) { continue }
      if (-not $r.title -and $l.Contains('"type":"custom-title"')) { $r.title = Get-JsonString $l 'customTitle' }
      if ($null -eq $r.window) {
        $w = [regex]::Matches($l, '"contextWindow":(\d+)')
        if ($w.Count -gt 0) { $r.window = [double]$w[$w.Count - 1].Groups[1].Value }
      }
      if ($l.Contains('"type":"progress"')) { continue }
      if ($null -eq $r.tokens -and $l.Contains('"subtype":"compact_boundary"')) { $r.compacted = $true; continue }
      if ($l.Contains('"type":"assistant"') -and -not $l.Contains('"isSidechain":true')) {
        $u = $l.LastIndexOf('"usage":{')
        if ($u -lt 0) { continue }
        $seg = $l.Substring($u)
        $sum = 0.0
        foreach ($k in @('input_tokens', 'cache_read_input_tokens', 'cache_creation_input_tokens')) {
          $m = [regex]::Match($seg, '"' + $k + '":(\d+)')
          if ($m.Success) { $sum += [double]$m.Groups[1].Value }
        }
        if ($sum -le 0) { continue }
        if ($sum -gt $r.maxTokens) { $r.maxTokens = $sum }
        if ($null -eq $r.tokens) { $r.tokens = $sum; $r.model = Get-JsonString $l 'model' }
      }
    }
    $r
  }

  $cache = @{}
  $nextLimits = [datetime]::MinValue; $nextEvents = [datetime]::MinValue; $nextChats = [datetime]::MinValue; $nextHistory = [datetime]::MinValue
  while (-not $sync.Stop) {
    $now = [datetime]::UtcNow
    # Plan limits: every 60 s, 20 s after a failure.
    if ($sync.Force -or $now -ge $nextLimits) {
      $sync.Force = $false
      try {
        $text = Get-Text $sync.Url 20000
        $claude = ($text | ConvertFrom-Json).tools | Where-Object { $_.id -eq 'claude' } | Select-Object -First 1
        if (-not $claude) { throw 'Observatory has no Claude card' }
        $sync.Data = $claude; $sync.FetchedAt = [datetime]::UtcNow; $sync.Error = $null; $sync.Fails = 0; $sync.Note = $null
        $nextLimits = $now.AddSeconds(60)
      } catch {
        $sync.Error = $_.Exception.Message; $sync.Fails++
        $running = Get-Process -Name 'Observatory', 'AI Control Center' -ErrorAction SilentlyContinue
        if ($sync.Fails -ge 2 -and -not $running -and (Test-Path $sync.Exe) -and ([datetime]::UtcNow - $sync.Launched).TotalMinutes -ge 10) {
          try { Start-Process -FilePath $sync.Exe -ArgumentList '--tray'; $sync.Launched = [datetime]::UtcNow; $sync.Note = 'started Observatory in the tray' } catch { $sync.Note = "could not start Observatory: $($_.Exception.Message)" }
        }
        $nextLimits = $now.AddSeconds(20)
      }
    }
    # 7-day history for the panel charts: at start, then hourly.
    if ($sync.WantHistory -and $now -ge $nextHistory) {
      $nextHistory = $now.AddMinutes(60)
      try {
        $h = (Get-Text ($sync.Base + '/api/limits/history?days=7') 20000) | ConvertFrom-Json
        $out = @{}
        foreach ($s in @($h.series)) {
          if ($s.tool -ne 'claude') { continue }
          $pts = New-Object System.Collections.ArrayList
          foreach ($pt in @($s.points)) { [void]$pts.Add(@([double]$pt[0], [double]$pt[1])) }
          $out[[string]$s.window] = @($pts)
        }
        $sync.History = $out
      } catch { $nextHistory = $now.AddMinutes(5) }
    }
    # Chat events from the hook timeline: every 20 s.
    # Observatory's rows are { id, actor, action, message, observed_at }; older names are accepted too.
    if ($sync.WantEvents -and $now -ge $nextEvents) {
      $nextEvents = $now.AddSeconds(20)
      try {
        $j = (Get-Text ($sync.Base + '/api/timeline?source=guard&limit=80') 15000) | ConvertFrom-Json
        $list = New-Object System.Collections.ArrayList
        foreach ($it in @($j.items)) {
          $actor = [string](First $it @('actor', 'agent'))
          $atRaw = First $it @('observed_at', 'at')
          if ($actor -ne 'claude' -or -not $atRaw) { continue }
          $name = [string](First $it @('action', 'tool'))
          $detail = [string](First $it @('message', 'detail'))
          $pm = [regex]::Match($detail, 'session ([0-9a-fA-F]{8})')
          $at = [datetime]::Parse([string]$atRaw, $Inv, $Utc)
          $id = if ($it.id) { [string]$it.id } else { '{0}|{1}|{2}' -f $atRaw, $name, $detail }
          [void]$list.Add(@{ id = $id; name = $name; at = $at; text = $detail; prefix = $(if ($pm.Success) { $pm.Groups[1].Value.ToLowerInvariant() } else { '' }) })
        }
        $sync.Events = @($list | Sort-Object { $_.at }); $sync.EventsAt = [datetime]::UtcNow; $sync.EventsError = $null
      } catch { $sync.EventsError = $_.Exception.Message }
    }
    # Transcripts: list every 5 s (cheap), read only files that changed.
    if ($sync.WantChats -and $now -ge $nextChats) {
      $nextChats = $now.AddSeconds(5)
      try {
        $root = Join-Path $env:USERPROFILE '.claude\projects'
        if (-not (Test-Path $root)) { throw 'no Code transcripts folder' }
        $cutoff = $now.AddMinutes(-60)
        $found = New-Object System.Collections.ArrayList
        foreach ($d in ([IO.DirectoryInfo]::new($root)).EnumerateDirectories()) {
          foreach ($f in $d.EnumerateFiles('*.jsonl')) { if ($f.LastWriteTimeUtc -ge $cutoff) { [void]$found.Add($f) } }
        }
        $chats = New-Object System.Collections.ArrayList
        $keep = @{}
        foreach ($f in @($found | Sort-Object LastWriteTimeUtc -Descending | Select-Object -First 8)) {
          $key = $f.FullName; $keep[$key] = $true
          $c = $cache[$key]
          if (-not $c) { $c = @{ head = (Get-Head $key); size = -1; stamp = [datetime]::MinValue; tail = $null; title = $null }; $cache[$key] = $c }
          if ($c.size -ne $f.Length -or $c.stamp -ne $f.LastWriteTimeUtc) {
            $c.tail = Get-Tail $key; $c.size = $f.Length; $c.stamp = $f.LastWriteTimeUtc
            if ($c.tail.title) { $c.title = $c.tail.title }
          }
          $t = $c.tail
          $title = if ($c.title) { $c.title } elseif ($c.head.title) { $c.head.title } elseif ($c.head.prompt) { $c.head.prompt } elseif ($c.head.cwd) { $c.head.cwd } else { $f.BaseName.Substring(0, 8) }
          $window = 200000; $src = 'unknown'
          if ($t.window) { $window = $t.window; $src = 'reported' }
          elseif ($t.maxTokens -gt 200000 -or ($t.model -and $t.model -like '*1m*')) { $window = 1000000; $src = 'estimate' }
          [void]$chats.Add(@{
            id = $f.BaseName; prefix = $f.BaseName.Substring(0, [Math]::Min(8, $f.BaseName.Length)).ToLowerInvariant()
            title = $title; folder = $c.head.cwd; tokens = $t.tokens; window = $window; windowSrc = $src
            compacted = $t.compacted; lastWrite = $f.LastWriteTimeUtc; path = $key
          })
        }
        foreach ($k in @($cache.Keys)) { if (-not $keep.ContainsKey($k)) { $cache.Remove($k) } }
        $sync.Chats = @($chats); $sync.ChatsAt = [datetime]::UtcNow; $sync.ChatsError = $null
      } catch { $sync.ChatsError = $_.Exception.Message; $sync.Chats = @() }
    }
    Start-Sleep -Milliseconds 500
  }
}
if (-not $SelfTest) {
  $rs = [runspacefactory]::CreateRunspace(); $rs.ApartmentState = 'MTA'; $rs.Open()
  $worker = [powershell]::Create(); $worker.Runspace = $rs
  [void]$worker.AddScript($fetch).AddArgument($sync)
  $workerHandle = $worker.BeginInvoke()
}

# ---------- state ----------
$state = Read-State
$checks = Read-Checks
if ($Evidence) { $state.evidenceUntil = (Get-Date).AddHours(24).ToString('o') }
if ($SelfTest) { $script:NoSave = $true }
$script:EffectOff = @{}      # id -> error message: off for this run only (spec 18.2)
$script:Trimmed = @{}        # id -> $true: governor stepped it down (18.3)
$script:OnBattery = $false
$script:Fullscreen = $false
$script:BreakOnce = $Break
$script:ErrCount = 0
function Test-Feat([string]$id) { [bool]$state.features[$id] }
# What an effect actually uses: its switch, minus errors, governor steps, battery and blocks.
function Test-On([string]$id) {
  if (-not (Test-Feat $id)) { return $false }
  if ($script:EffectOff.ContainsKey($id) -or $script:Trimmed.ContainsKey($id)) { return $false }
  if ($script:OnBattery -and @('outside', 'desktopWeather', 'bigMoments') -contains $id) { return $false }
  if ($id -eq 'desktopWeather' -and $checks.desktopWeatherBlocked) { return $false }
  $true
}
function Invoke-Effect([string]$id, [scriptblock]$body) {
  if ($script:EffectOff.ContainsKey($id)) { return }
  try {
    if ($script:BreakOnce -and $script:BreakOnce -eq $id) { $script:BreakOnce = $null; throw "self-test break in $id" }
    & $body
  } catch {
    $script:EffectOff[$id] = $_.Exception.Message; $script:ErrCount++
    Write-OrbLog ('effect {0} off: {1} @ line {2}' -f $id, $_.Exception.Message, $_.InvocationInfo.ScriptLineNumber)
    try { Reset-Effect $id } catch {}
  }
}

# ---------- window ----------
[xml]$xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Pace Orb" WindowStyle="None" AllowsTransparency="True" Background="Transparent"
        Topmost="True" ShowInTaskbar="False" ShowActivated="False" ResizeMode="NoResize" SizeToContent="WidthAndHeight"
        FontFamily="Segoe UI">
  <StackPanel x:Name="Root" Orientation="Horizontal">
    <StackPanel.LayoutTransform><ScaleTransform ScaleX="1" ScaleY="1"/></StackPanel.LayoutTransform>
    <Grid x:Name="Orb" Width="96" Height="96" Cursor="Hand" FlowDirection="LeftToRight" VerticalAlignment="Top">
      <Ellipse x:Name="Glow" Width="68" Height="68" Opacity="0.25" Fill="#7A8290">
        <Ellipse.Effect><BlurEffect Radius="16"/></Ellipse.Effect>
      </Ellipse>
      <Ellipse x:Name="Outline" Width="70.5" Height="70.5" StrokeThickness="1.5" Stroke="#F18A59" Visibility="Collapsed"/>
      <Ellipse x:Name="Body" Width="65" Height="65" StrokeThickness="1"/>
      <Ellipse x:Name="Tint" Width="64" Height="64" Opacity="0" Fill="#000000" IsHitTestVisible="False"/>
      <Canvas x:Name="Scene" Width="96" Height="96" IsHitTestVisible="False"/>
      <Canvas x:Name="Weather" Width="96" Height="96" IsHitTestVisible="False"/>
      <Canvas Width="96" Height="96" IsHitTestVisible="False">
        <Ellipse x:Name="TextBack" Canvas.Left="34.5" Canvas.Top="34.5" Width="27" Height="27" Fill="#05070C" Opacity="0.45" Visibility="Collapsed"/>
        <Ellipse x:Name="Track7" Canvas.Left="20" Canvas.Top="20" Width="56" Height="56" StrokeThickness="4"/>
        <Ellipse x:Name="Track5" Canvas.Left="27" Canvas.Top="27" Width="42" Height="42" StrokeThickness="4"/>
        <Path x:Name="ArcSeven" StrokeThickness="4"/>
        <Path x:Name="ArcFive" StrokeThickness="4"/>
        <Line x:Name="TickSeven" StrokeThickness="1.8" StrokeStartLineCap="Round" StrokeEndLineCap="Round"/>
        <Line x:Name="TickFive" StrokeThickness="1.8" StrokeStartLineCap="Round" StrokeEndLineCap="Round"/>
      </Canvas>
      <Grid x:Name="TextBox" IsHitTestVisible="False">
        <TextBlock x:Name="Big" Text="--" FontSize="13.5" FontWeight="SemiBold" HorizontalAlignment="Center" VerticalAlignment="Top" Margin="0,36,0,0"/>
        <TextBlock x:Name="Small" Text="..." FontSize="7" HorizontalAlignment="Center" VerticalAlignment="Top" Margin="0,51.5,0,0"/>
      </Grid>
      <Canvas x:Name="Dots" Width="96" Height="96" IsHitTestVisible="False"/>
      <Canvas x:Name="Fx" Width="96" Height="96" IsHitTestVisible="False"/>
      <Image x:Name="Fade" Width="96" Height="96" IsHitTestVisible="False" Opacity="0"/>
    </Grid>
    <Border x:Name="Panel" Visibility="Collapsed" VerticalAlignment="Top" Margin="2,0,2,0" Padding="10,4,12,8" FlowDirection="LeftToRight"
            CornerRadius="10" Background="#F0141820" BorderBrush="#40FFFFFF" BorderThickness="1">
      <StackPanel Width="404">
        <StackPanel Orientation="Horizontal" Margin="0,0,0,6">
          <Border x:Name="TabRead" Padding="8,3,8,3" Cursor="Hand" BorderThickness="0,0,0,2" Background="Transparent">
            <TextBlock x:Name="TabReadText" Text="Readings" FontSize="11"/>
          </Border>
          <Border x:Name="TabSw" Padding="8,3,8,3" Cursor="Hand" BorderThickness="0,0,0,2" Background="Transparent">
            <TextBlock x:Name="TabSwText" Text="Switches" FontSize="11"/>
          </Border>
        </StackPanel>
        <StackPanel x:Name="PageRead">
          <TextBlock x:Name="LineFive"  Foreground="#F5F7FA" FontSize="11.5"/>
          <TextBlock x:Name="PaceFive"  Foreground="#B8C0CC" FontSize="10.5" Margin="0,0,0,3" TextWrapping="Wrap"/>
          <Canvas x:Name="Chart5" Width="404" Height="64" Margin="0,0,0,4" Visibility="Collapsed" ClipToBounds="True"/>
          <TextBlock x:Name="LineSeven" Foreground="#F5F7FA" FontSize="11.5"/>
          <TextBlock x:Name="PaceSeven" Foreground="#B8C0CC" FontSize="10.5" TextWrapping="Wrap"/>
          <Canvas x:Name="Bars" Width="404" Height="46" Margin="0,4,0,0" Visibility="Collapsed"/>
          <TextBlock x:Name="ChatHead" Text="CODE CHATS: CONTEXT" Foreground="#8A93A0" FontSize="9.5" Margin="0,6,0,2"/>
          <StackPanel x:Name="ChatList"/>
          <TextBlock x:Name="LineFoot"  Foreground="#8A93A0" FontSize="9.5" Margin="0,5,0,0" TextWrapping="Wrap"/>
        </StackPanel>
        <StackPanel x:Name="PageSw" Visibility="Collapsed"/>
      </StackPanel>
    </Border>
  </StackPanel>
</Window>
'@
$win = [Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader $xaml))
$ui = @{}
foreach ($n in 'Root','Orb','Glow','Outline','Body','Tint','Scene','Weather','TextBack','Track7','Track5','ArcSeven','ArcFive','TickSeven','TickFive','TextBox','Big','Small','Dots','Fx','Fade',
               'Panel','TabRead','TabReadText','TabSw','TabSwText','PageRead','PageSw','LineFive','PaceFive','Chart5','LineSeven','PaceSeven','Bars','ChatHead','ChatList','LineFoot') { $ui[$n] = $win.FindName($n) }
$ui.Scale = $ui.Root.LayoutTransform
$ui.TextShift = [Windows.Media.TranslateTransform]::new(0, 0)
$ui.TextBox.RenderTransform = $ui.TextShift
$ui.PanelShift = [Windows.Media.TranslateTransform]::new(0, 0)
$ui.Panel.RenderTransform = $ui.PanelShift
$ui.Scene.Clip = [Windows.Media.EllipseGeometry]::new([Windows.Point]::new(48, 48), 31.5, 31.5)
$ui.Weather.Clip = [Windows.Media.EllipseGeometry]::new([Windows.Point]::new(48, 48), 31.5, 31.5)

$CX = 48.0; $CY = 48.0; $R7 = 26.0; $R5 = 19.0; $RM = 38.0

# ---------- drawing helpers ----------
function F([double]$x) { $x.ToString('0.###', $Inv) }
$script:BrushCache = @{}
function Get-Brush([string]$hex, [double]$opacity = 1.0) {
  $k = $hex + '|' + $opacity
  $b = $script:BrushCache[$k]
  if ($b) { return $b }
  $b = [Windows.Media.SolidColorBrush]::new([Windows.Media.ColorConverter]::ConvertFromString($hex))
  $b.Opacity = $opacity; $b.Freeze()
  if ($script:BrushCache.Count -lt 400) { $script:BrushCache[$k] = $b }
  $b
}
function Get-Color([string]$hex, [double]$alpha = 1.0) {
  $c = [Windows.Media.ColorConverter]::ConvertFromString($hex)
  [Windows.Media.Color]::FromArgb([byte][Math]::Round(255 * [Math]::Max(0, [Math]::Min(1, $alpha))), $c.R, $c.G, $c.B)
}
function New-Circle([double]$cx, [double]$cy, [double]$r, $fill, $stroke = $null, [double]$sw = 0) {
  $e = [Windows.Shapes.Ellipse]::new()
  $e.Width = 2 * $r + $sw; $e.Height = 2 * $r + $sw
  if ($fill) { $e.Fill = $fill }
  if ($stroke) { $e.Stroke = $stroke; $e.StrokeThickness = $sw }
  [Windows.Controls.Canvas]::SetLeft($e, $cx - $r - $sw / 2); [Windows.Controls.Canvas]::SetTop($e, $cy - $r - $sw / 2)
  $e
}
function New-PathShape([string]$data, $fill, $stroke = $null, [double]$sw = 0) {
  $p = [Windows.Shapes.Path]::new(); $p.Data = [Windows.Media.Geometry]::Parse($data)
  if ($fill) { $p.Fill = $fill }
  if ($stroke) { $p.Stroke = $stroke; $p.StrokeThickness = $sw; $p.StrokeStartLineCap = 'Round'; $p.StrokeEndLineCap = 'Round' }
  $p
}
function New-Text([string]$text, [double]$size, $brush, [double]$x, [double]$y, [string]$font = 'Segoe UI') {
  $t = [Windows.Controls.TextBlock]::new(); $t.Text = $text; $t.FontSize = $size; $t.Foreground = $brush
  $t.FontFamily = [Windows.Media.FontFamily]::new($font)
  [Windows.Controls.Canvas]::SetLeft($t, $x); [Windows.Controls.Canvas]::SetTop($t, $y)
  $t
}
$script:FrameRate = 20
function New-Anim([double]$from, [double]$to, [double]$sec, [switch]$Reverse, [switch]$Forever, [double]$begin = 0, [switch]$Ease) {
  $a = [Windows.Media.Animation.DoubleAnimation]::new($from, $to, [Windows.Duration]::new([TimeSpan]::FromSeconds($sec)))
  if ($Reverse) { $a.AutoReverse = $true }
  if ($Forever) { $a.RepeatBehavior = [Windows.Media.Animation.RepeatBehavior]::Forever }
  if ($begin -gt 0) { $a.BeginTime = [TimeSpan]::FromSeconds($begin) }
  if ($Ease) { $e = [Windows.Media.Animation.CubicEase]::new(); $e.EasingMode = 'EaseOut'; $a.EasingFunction = $e }
  [Windows.Media.Animation.Timeline]::SetDesiredFrameRate($a, $script:FrameRate)
  $a
}
# Same seeded generator as the mocks, so scenes match them.
$script:Seed = [long]1
function Set-Seed([long]$s) { $script:Seed = $s }
function Rnd { $script:Seed = ($script:Seed * 16807) % 2147483647; $script:Seed / 2147483647.0 }

function New-ArcGeometry([double]$r, [double]$f) {
  if ($f -le 0.003) { return [Windows.Media.Geometry]::Empty }
  if ($f -ge 0.999) { $f = 0.999 }
  $a = 2 * [Math]::PI * $f
  $x = $CX + $r * [Math]::Sin($a); $y = $CY - $r * [Math]::Cos($a)
  $large = if ($f -gt 0.5) { 1 } else { 0 }
  [Windows.Media.Geometry]::Parse([string]::Format($Inv, 'M {0},{1} A {2},{2} 0 {3} 1 {4},{5}', $CX, ($CY - $r), $r, $large, $x, $y))
}
function New-RingGeometry([double]$r) {
  # Full circle from 12 o'clock, clockwise: drawn with a dash one circumference long.
  [Windows.Media.Geometry]::Parse([string]::Format($Inv, 'M {0},{1} A {2},{2} 0 1 1 {0},{3} A {2},{2} 0 1 1 {0},{1}', $CX, ($CY - $r), $r, ($CY + $r)))
}
function Get-Pt([double]$r, [double]$f, [double]$cx = 48, [double]$cy = 48) {
  $a = 2 * [Math]::PI * $f
  @(($cx + $r * [Math]::Sin($a)), ($cy - $r * [Math]::Cos($a)))
}
function Set-Tick($line, [double]$r, [double]$f) {
  if ($f -lt 0 -or $f -gt 1 -or -not (Test-Feat 'paceTicks')) { $line.Visibility = 'Hidden'; return }
  $line.Visibility = 'Visible'
  $p1 = Get-Pt ($r - 2) $f; $p2 = Get-Pt ($r + 3.5) $f
  $line.X1 = $p1[0]; $line.Y1 = $p1[1]; $line.X2 = $p2[0]; $line.Y2 = $p2[1]
}
function Format-Span([TimeSpan]$t) {
  if ($t.TotalMinutes -lt 1) { return 'now' }
  if ($t.TotalHours -lt 1) { return '{0}m' -f [int][Math]::Floor($t.TotalMinutes) }
  if ($t.TotalDays -lt 1) { return '{0}h {1:00}m' -f [int][Math]::Floor($t.TotalHours), $t.Minutes }
  '{0}d {1}h' -f [int][Math]::Floor($t.TotalDays), $t.Hours
}
function Format-When([datetime]$local) {
  if ($local.Date -eq (Get-Date).Date) { return $local.ToString('h:mm tt', $Inv) }
  $local.ToString('ddd h:mm tt', $Inv)
}
function Format-Short([datetime]$local) { $local.ToString('h:mm', $Inv) + $(if ($local.Hour -ge 12) { 'p' } else { 'a' }) }
function Format-Tokens([double]$t) {
  if ($t -ge 1000000) { return '{0}M' -f ($t / 1000000).ToString('0.0', $Inv) }
  '{0}k' -f [int][Math]::Round($t / 1000)
}
function Test-Motion { (Test-On 'ambient') -and [Windows.SystemParameters]::ClientAreaAnimation -and -not $script:SelfTesting }

# The five looks and their scenes and weather.
. (Join-Path $script:Dir 'looks.ps1')

# ---------- readings ----------
# One limit window -> what to draw and say (spec 6.1).
function Get-Reading($w, [double]$lengthHours) {
  if (-not $w -or $null -eq $w.usedPct) { return $null }
  $now = [datetime]::UtcNow
  $used = [double]$w.usedPct
  $r = @{ used = $used; fill = [Math]::Min(1.0, $used / 100); tick = -1; level = 'good'; reset = $null; pace = ''; resetsAt = [string]$w.resetsAt; underPace = $false; eta = $null; length = $lengthHours }
  $hits = [bool]($w.pace -and $w.pace.hitsBeforeReset)
  $eta = if ($w.pace -and $null -ne $w.pace.etaMs) { [double]$w.pace.etaMs } else { $null }
  $projected = $null
  if ($w.resetsAt) {
    $reset = [datetime]::Parse($w.resetsAt, $Inv, [Globalization.DateTimeStyles]'AdjustToUniversal,AssumeUniversal')
    $r.reset = $reset
    $length = [TimeSpan]::FromHours($lengthHours)
    $elapsed = ($now - ($reset - $length)).TotalSeconds / $length.TotalSeconds
    $elapsed = [Math]::Max(0.0, [Math]::Min(1.0, $elapsed))
    $r.tick = $elapsed
    $r.underPace = $used -lt $elapsed * 100 - 2
    $wordsProj = if ($elapsed -ge 0.08) { $used / $elapsed } else { $null }
    if ($elapsed -ge 0.15) { $projected = $used / $elapsed }
    if ($used -ge 100) { $r.pace = 'used up; comes back at the reset' }
    elseif ($hits -and $null -ne $eta) {
      $r.eta = $now.AddMilliseconds($eta)
      $r.pace = 'ahead of pace; at this rate it runs out near {0}' -f (Format-When $r.eta.ToLocalTime())
    } elseif ($null -ne $wordsProj) {
      $word = if ($used -gt $elapsed * 100 + 2) { 'ahead of pace' } elseif ($r.underPace) { 'under pace' } else { 'on pace' }
      $r.pace = if ($wordsProj -ge 100) { "$word; at this rate it runs out before the reset" } else { '{0}; at this rate about {1}% by the reset' -f $word, [int][Math]::Round($wordsProj) }
      if ($wordsProj -ge 100 -and $elapsed -gt 0) { $r.eta = ($reset - $length).AddSeconds($length.TotalSeconds * $elapsed * 100 / $used) }
    } else { $r.pace = 'window just started' }
  }
  if ($used -ge 90 -or ($hits -and $null -ne $eta -and $eta -lt 2700000)) { $r.level = 'serious' }
  elseif ($used -ge 70 -or $hits -or ($null -ne $projected -and $projected -ge 100)) { $r.level = 'warn' }
  $r
}

# Chat state from its transcript time and its newest hook event (spec 8).
function Get-ChatView($c, $events, [datetime]$now, [bool]$haveEvents) {
  $E = $null
  if ($haveEvents) { foreach ($e in $events) { if ($e.prefix -eq $c.prefix -and $e.name -ne 'PreCompact') { $E = $e } } }
  $lw = [datetime]$c.lastWrite
  $since = ($now - $lw).TotalSeconds
  $st = 'resting'; $words = ''; $askAt = $null
  if ($E) {
    $isAsk = ($E.name -eq 'PermissionRequest') -or ($E.name -eq 'Notification' -and $E.text -match 'permission')
    if ($isAsk -and $E.at -ge $lw.AddSeconds(-5) -and ($now - $E.at).TotalMinutes -lt 30) { $st = 'needs'; $words = 'needs you (permission)'; $askAt = $E.at }
  }
  # A Stop newer than the last transcript write wins over "working" (the write that ends a turn).
  if ($st -eq 'resting' -and $E -and $E.name -eq 'Stop' -and $E.at -ge $lw.AddSeconds(-5) -and ($now - $E.at).TotalMinutes -lt 10) {
    $st = 'finished'; $words = 'finished {0} ago' -f (Format-Span ($now - $E.at))
  }
  if ($st -eq 'resting') {
    $stopped = $E -and @('Stop', 'SessionEnd') -contains $E.name
    if ($since -lt 20 -or ($haveEvents -and $E -and -not $stopped -and $since -lt 120)) { $st = 'working'; $words = 'working' }
    elseif ($E -and $E.name -eq 'Stop' -and ($now - $E.at).TotalMinutes -lt 10) { $st = 'finished'; $words = 'finished {0} ago' -f (Format-Span ($now - $E.at)) }
  }
  $tokens = $c.tokens
  $v = @{ prefix = $c.prefix; title = $c.title; state = $st; words = $words; askAt = $askAt; unknown = $false; fill = 0.0; pct = $null; tokens = $tokens; src = $c.windowSrc; level = 'calm'; text = ''; short = '' }
  if ($c.compacted -or $null -eq $tokens) {
    $v.unknown = $true; $v.text = if ($c.compacted) { 'compacted, no reading yet' } else { 'no reading yet' }; $v.short = $v.text
  } else {
    $v.fill = [Math]::Min(1.0, [double]$tokens / [double]$c.window)
    $v.pct = [int][Math]::Round(100 * $v.fill)
    if ($c.windowSrc -eq 'unknown') {
      $v.unknown = $true
      $v.text = '{0} tokens  window size unknown, shown against {1}' -f (Format-Tokens $tokens), (Format-Tokens $c.window)
      $v.short = '{0} tokens {1} estimate' -f (Format-Tokens $tokens), $Dot
    } else {
      $v.text = '{0}%{1}' -f $v.pct, $(if ($c.windowSrc -eq 'estimate') { ' (estimate)' } else { '' })
      $v.short = $v.text
    }
    if ($v.pct -ge 85) { $v.level = 'serious' } elseif ($v.pct -ge 70) { $v.level = 'warn' }
  }
  $v
}

# ---------- dots ----------
$script:DotKey = ''
$script:DotPos = @{}
function Update-Dots($views) {
  $L = Get-LookDef
  $show = (Test-Feat 'chatDots')
  $states = (Test-Feat 'chatStates')
  $motion = Test-Motion
  $sorted = @($views | Sort-Object { $_.fill })
  $key = ($sorted | ForEach-Object { '{0}:{1}:{2}:{3}:{4}' -f $_.prefix, [int](200 * $_.fill), $_.state, $_.unknown, $_.level }) -join '|'
  $key = '{0}|{1}|{2}|{3}|{4}' -f $state.look, $show, $states, $motion, $key
  if ($key -eq $script:DotKey) { return }
  $script:DotKey = $key
  $ui.Dots.Children.Clear(); $script:DotPos = @{}
  $minGap = 14.0 / 360.0
  $prev = -1.0
  foreach ($v in $sorted) {
    $f = $v.fill
    if ($prev -ge 0 -and $f -lt $prev + $minGap) { $f = $prev + $minGap }
    $prev = $f
    $script:DotPos[$v.prefix] = $f
  }
  if (-not $show) { return }
  $outline = if ($L.light) { Get-Brush '#FFFFFF' } else { Get-Brush '#0C0F15' }
  $haloB = if ($L.light) { Get-Brush '#1D2128' } else { Get-Brush '#FFFFFF' }
  foreach ($v in $sorted) {
    $p = Get-Pt $RM $script:DotPos[$v.prefix]
    $hex = if ($v.level -eq 'calm') { $L.pal.calm } else { $L.pal[$v.level] }
    $col = Get-Brush $hex
    if ($states -and $v.state -eq 'needs') { [void]$ui.Dots.Children.Add((New-Circle $p[0] $p[1] 6.2 $null $haloB 1.4)) }
    if ($states -and $v.state -eq 'working') {
      $pulse = New-Circle $p[0] $p[1] 5.4 $col
      $pulse.Opacity = 0.3
      [void]$ui.Dots.Children.Add($pulse)
      if ($motion) { $pulse.BeginAnimation([Windows.UIElement]::OpacityProperty, (New-Anim 0.12 0.45 1.1 -Reverse -Forever)) }
    }
    if ($v.unknown) {
      $fillB = if ($L.light) { Get-Brush '#E4DAC0' } else { Get-Brush '#151922' }
      [void]$ui.Dots.Children.Add((New-Circle $p[0] $p[1] 2.6 $fillB $col 1.4))
    } else {
      [void]$ui.Dots.Children.Add((New-Circle $p[0] $p[1] 3.2 $col $outline 1))
    }
  }
}

# ---------- rings with smooth sweeps (spec 17.9) ----------
$script:RingFill = @{ five = -1.0; seven = -1.0 }
function Set-Ring([string]$which, $path, [double]$r, [double]$fill) {
  $L = Get-LookDef
  if ($L.dash) {
    # Segmented rings jump.
    $path.BeginAnimation([Windows.Shapes.Shape]::StrokeDashOffsetProperty, $null)
    $path.Data = New-ArcGeometry $r $fill
    $script:RingFill[$which] = $fill
    return
  }
  $circ = 2 * [Math]::PI * $r / 4.0   # dash units are stroke widths (4)
  if (-not ($path.Tag -is [string]) -or $path.Tag -ne "ring$r") {
    $path.Data = New-RingGeometry $r
    $path.StrokeDashArray = [Windows.Media.DoubleCollection]::new([double[]]@($circ, $circ))
    $path.StrokeDashCap = 'Round'
    $path.Tag = "ring$r"
  }
  $path.Visibility = if ($fill -le 0.003) { 'Hidden' } else { 'Visible' }
  $target = $circ * (1 - [Math]::Min(0.999, $fill))
  $old = $script:RingFill[$which]
  if ($old -ge 0 -and [Math]::Abs($old - $fill) -gt 0.002 -and (Test-Feat 'transitions') -and -not $script:SelfTesting) {
    $from = $path.StrokeDashOffset
    $a = New-Anim $from $target 0.6 -Ease
    $a.FillBehavior = 'Stop'
    $path.StrokeDashOffset = $target
    $path.BeginAnimation([Windows.Shapes.Shape]::StrokeDashOffsetProperty, $a)
  } elseif ([Math]::Abs($old - $fill) -gt 0.0005 -or $old -lt 0) {
    $path.BeginAnimation([Windows.Shapes.Shape]::StrokeDashOffsetProperty, $null)
    $path.StrokeDashOffset = $target
  }
  $script:RingFill[$which] = $fill
}

# The big number rolls one unit every 40 ms, for at most 600 ms.
$script:BigShown = $null; $script:BigTarget = $null
$script:RollTimer = [Windows.Threading.DispatcherTimer]::new()
$script:RollTimer.Interval = [TimeSpan]::FromMilliseconds(40)
$script:RollTimer.Add_Tick({
  try {
    $t = $script:BigTarget
    if ($null -eq $t -or $null -eq $script:BigShown -or $script:BigShown -eq $t) { $script:RollTimer.Stop(); return }
    $step = [Math]::Max(1, [Math]::Ceiling([Math]::Abs($t - $script:BigShown) / 15.0))
    if ($script:BigShown -lt $t) { $script:BigShown = [Math]::Min($t, $script:BigShown + $step) } else { $script:BigShown = [Math]::Max($t, $script:BigShown - $step) }
    Set-BigText ('{0}%' -f $script:BigShown)
  } catch { $script:RollTimer.Stop() }
})
function Set-BigText([string]$big) {
  $ui.Big.Text = $big
  $ui.Big.FontSize = if ($big.Length -gt 3) { 11.5 } else { 13.5 }
  $ui.Big.Margin = if ($big.Length -gt 3) { [Windows.Thickness]::new(0, 38, 0, 0) } else { [Windows.Thickness]::new(0, 36, 0, 0) }
}
function Set-Big($value) {
  if ($null -eq $value) { $script:BigShown = $null; $script:BigTarget = $null; $script:RollTimer.Stop(); Set-BigText '--'; return }
  $value = [int]$value
  if ($null -ne $script:BigShown -and $script:BigShown -ne $value -and (Test-Feat 'transitions') -and -not $script:SelfTesting) {
    $script:BigTarget = $value
    if (-not $script:RollTimer.IsEnabled) { $script:RollTimer.Start() }
    return
  }
  $script:RollTimer.Stop(); $script:BigShown = $value; $script:BigTarget = $value
  Set-BigText ('{0}%' -f $value)
}

# ---------- samples for the charts ----------
$script:Samples = New-Object System.Collections.ArrayList
if (-not $SelfTest -and (Test-Path $script:SamplesPath)) {
  try { $saved = Get-Content $script:SamplesPath -Raw | ConvertFrom-Json; foreach ($s in $saved) { [void]$script:Samples.Add(@([double]$s[0], [double]$s[1], [double]$s[2])) } } catch {}
}
$script:LastSampleAt = 0.0; $script:SamplesDirty = 0
function Add-Sample($five, $seven) {
  if (-not $five) { return }
  $t = [double]([DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds())
  $s7 = if ($seven) { $seven.used } else { -1 }
  $last = if ($script:Samples.Count -gt 0) { $script:Samples[$script:Samples.Count - 1] } else { $null }
  if ($last -and $last[1] -eq $five.used -and $last[2] -eq $s7 -and ($t - $last[0]) -lt 900000) { return }
  if ($last -and ($t - $last[0]) -lt 60000) { return }
  [void]$script:Samples.Add(@($t, [double]$five.used, [double]$s7))
  while ($script:Samples.Count -gt 400) { $script:Samples.RemoveAt(0) }
  $script:SamplesDirty++
  if ($script:SamplesDirty -ge 5 -and -not $script:NoSave) {
    try { (ConvertTo-Json -InputObject @($script:Samples) -Compress -Depth 3) | Set-Content -Path $script:SamplesPath -Encoding ASCII; $script:SamplesDirty = 0 } catch {}
  }
}

# ---------- the main redraw: readings, rings, number, dots, words ----------
# This path never calls into an effect (spec 18.2). It leaves what happened in $script:R.fx.
$script:Src = $sync
$script:Pulsing = $false
$script:LastTip = ''
$script:Summary = 'no reading yet'
$script:PrevLevels = @{}
$script:PrevReset = $null
$script:BreatheUntil = [datetime]::MinValue
$script:SeenEvents = $null
$script:PrevNeeds = @{}
$script:SelfTesting = [bool]$SelfTest
$script:ChatRowsKey = ''
$script:R = @{ fx = @() }
$Rank = @{ good = 0; warn = 1; serious = 2 }

function Update-Orb {
  $src = $script:Src
  $d = $src.Data
  $now = [datetime]::UtcNow
  if ($script:Look -ne $state.look) { Set-Look }
  $L = Get-LookDef
  $pal = $L.pal
  $fx = New-Object System.Collections.ArrayList
  $stale = $true; $five = $null; $seven = $null; $others = @()
  if ($d) {
    $five  = Get-Reading ($d.windows | Where-Object { $_.id -eq '5-hour' } | Select-Object -First 1) 5
    $seven = Get-Reading ($d.windows | Where-Object { $_.id -eq 'weekly' } | Select-Object -First 1) 168
    $others = @($d.windows | Where-Object { $_.id -ne '5-hour' -and $_.id -ne 'weekly' -and $null -ne $_.usedPct })
    $age = if ($d.observedAt) { ($now - [datetime]::Parse($d.observedAt, $Inv, [Globalization.DateTimeStyles]'AdjustToUniversal,AssumeUniversal')).TotalMinutes } else { 999 }
    $fetchAge = if ($src.FetchedAt) { ($now - $src.FetchedAt).TotalMinutes } else { 999 }
    $stale = $d.stale -or $age -gt 45 -or $fetchAge -gt 5
  }
  if (-not $stale) { Add-Sample $five $seven }

  # Chats.
  $haveEvents = ($null -ne $src.EventsAt) -and -not $src.EventsError
  $events = @($src.Events)
  $views = @()
  foreach ($c in @($src.Chats)) { if ($c) { $views += , (Get-ChatView $c $events $now $haveEvents) } }
  $askers = @($views | Where-Object { $_.state -eq 'needs' })
  $asks = $askers.Count
  $known = @($views | Where-Object { $null -ne $_.pct })
  $fullest = $known | Sort-Object { $_.fill } -Descending | Select-Object -First 1
  $ctxMax = if ($fullest) { $fullest.pct } else { 0 }
  $handoff = $null -ne ($known | Where-Object { $_.pct -ge 80 } | Select-Object -First 1)

  # New events: turns today, finished, compactions. The first look only marks them seen.
  $firstPass = $null -eq $script:SeenEvents
  if ($firstPass) { $script:SeenEvents = @{} }
  $today = (Get-Date).ToString('yyyy-MM-dd')
  if ($state.turns.date -ne $today) { $state.turns = @{ date = $today; count = 0; lastAt = '' }; Save-State }
  $lastAt = if ($state.turns.lastAt) { [datetime]::Parse([string]$state.turns.lastAt, $Inv, [Globalization.DateTimeStyles]'AdjustToUniversal,AssumeUniversal') } else { [datetime]::MinValue }
  $turnsBefore = [int]$state.turns.count
  foreach ($e in $events) {
    if ($e.name -eq 'Stop' -and $e.at -gt $lastAt -and $e.at.ToLocalTime().ToString('yyyy-MM-dd') -eq $today) {
      $state.turns.count = [int]$state.turns.count + 1; $lastAt = $e.at; $state.turns.lastAt = $e.at.ToString('o')
    }
    if ($script:SeenEvents.ContainsKey($e.id)) { continue }
    $script:SeenEvents[$e.id] = $true
    if ($firstPass -or ($now - $e.at).TotalMinutes -gt 2) { continue }
    if ($e.name -eq 'Stop') { [void]$fx.Add(@{ kind = 'finished'; prefix = $e.prefix; key = $e.id }) }
    if ($e.name -eq 'PreCompact') { [void]$fx.Add(@{ kind = 'compact'; prefix = $e.prefix; key = $e.id }) }
  }
  if ([int]$state.turns.count -ne $turnsBefore) {
    Save-State
    if (-not $firstPass) { [void]$fx.Add(@{ kind = 'turns'; from = $turnsBefore; count = [int]$state.turns.count; key = 'turns|' + $today + '|' + $state.turns.count }) }
  }
  $needNow = @{}
  foreach ($v in $askers) { $needNow[$v.prefix] = $true; if (-not $script:PrevNeeds.ContainsKey($v.prefix) -and -not $firstPass) { [void]$fx.Add(@{ kind = 'needs'; prefix = $v.prefix; key = 'needs|' + $v.prefix + '|' + $v.askAt.ToString('o') }) } }
  $script:PrevNeeds = $needNow

  # Rings.
  $dim = if ($stale) { 0.45 } else { 1.0 }
  $worst = 'idle'
  foreach ($x in @($five, $seven)) { if ($x -and ($worst -eq 'idle' -or $Rank[$x.level] -gt $Rank[$worst])) { $worst = $x.level } }
  if ($stale) { $worst = 'idle' }
  $usedUp = ($five -and $five.used -ge 100) -or ($seven -and $seven.used -ge 100)
  foreach ($pair in @(@('five', $five, $ui.ArcFive, $ui.TickFive, $R5), @('seven', $seven, $ui.ArcSeven, $ui.TickSeven, $R7))) {
    $x = $pair[1]
    if ($x) {
      $lvl = if ($stale) { 'idle' } else { $x.level }
      Set-Ring $pair[0] $pair[2] $pair[4] $x.fill
      $pair[2].Stroke = Get-Brush $pal[$lvl] $dim
      if ($stale) { $pair[3].Visibility = 'Hidden' } else { Set-Tick $pair[3] $pair[4] $x.tick }
      $prevLvl = $script:PrevLevels[$pair[0]]
      if (-not $stale -and $prevLvl -and $prevLvl -ne $x.level -and -not $script:SelfTesting) {
        if ($Rank[$x.level] -gt $Rank[$prevLvl]) { $script:BreatheUntil = $now.AddSeconds(60) }
        [void]$fx.Add(@{ kind = 'level'; ring = $pair[0]; level = $x.level; worse = ($Rank[$x.level] -gt $Rank[$prevLvl]); key = ('{0}|{1}|{2}' -f $pair[0], $x.level, $x.resetsAt) })
      }
      if (-not $stale) { $script:PrevLevels[$pair[0]] = $x.level }
    } else {
      $pair[2].Visibility = 'Hidden'; $pair[2].Data = [Windows.Media.Geometry]::Empty; $pair[2].Tag = $null; $script:RingFill[$pair[0]] = -1.0
      $pair[3].Visibility = 'Hidden'
    }
  }
  # 5-hour window rolled over.
  if ($five -and $five.reset) {
    if ($script:PrevReset -and $five.reset -gt $script:PrevReset.AddMinutes(30) -and -not $script:SelfTesting) { [void]$fx.Add(@{ kind = 'reset'; key = 'reset|' + $five.resetsAt }) }
    $script:PrevReset = $five.reset
  }

  # Centre number.
  $bigVal = $null
  switch ($state.centre) {
    'seven' { if ($seven) { $bigVal = [int][Math]::Round($seven.used) } }
    'chat'  { if ($fullest) { $bigVal = $fullest.pct } }
    default { if ($five) { $bigVal = [int][Math]::Round($five.used) } }
  }
  Set-Big $bigVal
  $ui.Big.Opacity = if ($state.centre -eq 'chat') { 1.0 } else { $dim * $(if ($usedUp -and $state.look -eq 'terminal' -and (Test-On 'weather')) { 0.7 } else { 1.0 }) }
  $ring = if ($state.centre -eq 'seven') { $seven } else { $five }
  $small = ''
  if ((Test-Feat 'chatStates') -and $asks -gt 0) { $small = if ($asks -eq 1) { '1 asks' } else { "$asks ask" } }
  elseif ((Test-Feat 'handoffCue') -and $handoff) { $small = 'handoff' }
  elseif (-not $d) { $small = if ($src.Error) { 'off' } else { '...' } }
  elseif ($stale) { $small = 'old' }
  elseif ($ring -and $ring.used -ge 100 -and $ring.reset) { $small = Format-Short $ring.reset.ToLocalTime() }
  elseif ((Test-Feat 'countdown') -and $ring -and $ring.reset) { $small = Format-Span ($ring.reset - $now) }
  $ui.Small.Text = $small

  # Glow and breathing (spec 6.1): coral and not used up, or 60 s after a ring got worse.
  $ui.Glow.Fill = Get-Brush $pal[$worst]
  $coralLive = $false
  foreach ($x in @($five, $seven)) { if ($x -and $x.level -eq 'serious' -and $x.used -lt 100) { $coralLive = $true } }
  $urgent = (Test-Feat 'breathe') -and -not $stale -and ($coralLive -or $now -lt $script:BreatheUntil)
  $motion = Test-Motion
  if ($urgent -and $motion -and -not $script:Pulsing) {
    $ui.Glow.BeginAnimation([Windows.UIElement]::OpacityProperty, (New-Anim 0.25 0.95 1.6 -Reverse -Forever)); $script:Pulsing = $true
  } elseif ((-not $urgent -or -not $motion) -and $script:Pulsing) {
    $ui.Glow.BeginAnimation([Windows.UIElement]::OpacityProperty, $null); $script:Pulsing = $false
  }
  if (-not $script:Pulsing) { $ui.Glow.Opacity = if ($worst -eq 'idle') { 0.25 } elseif ($urgent) { 0.9 } else { 0.5 } }
  $ui.Outline.Visibility = if ($urgent -and -not $motion) { 'Visible' } else { 'Collapsed' }
  $ui.Outline.Stroke = Get-Brush $pal.serious

  Update-Dots $views

  # Words: never colour alone.
  $line = {
    param($label, $x)
    if (-not $x) { return @("$label  no reading", '') }
    $when = if ($x.reset) { 'resets {0} (in {1})' -f (Format-When $x.reset.ToLocalTime()), (Format-Span ($x.reset - $now)) } else { 'no reset time' }
    @(('{0}  {1}%  {2}' -f $label, [int][Math]::Round($x.used), $when), $x.pace)
  }
  $l5 = & $line '5-hour' $five; $l7 = & $line '7-day' $seven
  $ui.LineFive.Text = $l5[0]; $ui.PaceFive.Text = $l5[1]; $ui.LineSeven.Text = $l7[0]; $ui.PaceSeven.Text = $l7[1]
  $chatLines = @()
  foreach ($v in ($views | Sort-Object { $_.fill } -Descending)) {
    $tags = @()
    if ((Test-Feat 'chatStates') -and $v.words) { $tags += $v.words }
    if ((Test-Feat 'handoffCue') -and $null -ne $v.pct -and $v.pct -ge 80) { $tags += 'time for a handoff' }
    $chatLines += , @($v, $tags)
  }
  $showChats = (Test-Feat 'chatDots')
  $ui.ChatHead.Visibility = if ($showChats) { 'Visible' } else { 'Collapsed' }
  $ui.ChatList.Visibility = $ui.ChatHead.Visibility
  $charts = Test-On 'panelCharts'
  $rowsKey = (($chatLines | ForEach-Object { $_[0].title + $_[0].text + ($_[1] -join ',') + $_[0].level + $_[0].unknown }) -join '/') + $state.look + $charts
  if ($showChats -and $rowsKey -ne $script:ChatRowsKey) {
    $script:ChatRowsKey = $rowsKey
    $ui.ChatList.Children.Clear()
    if ($chatLines.Count -eq 0) {
      $tb = [Windows.Controls.TextBlock]::new(); $tb.Text = if ($src.ChatsError) { "no reading: $($src.ChatsError)" } else { 'no live Code chats in the last hour' }
      $tb.Foreground = Get-Brush '#B8C0CC'; $tb.FontSize = 10.5
      [void]$ui.ChatList.Children.Add($tb)
    }
    foreach ($cl in $chatLines) {
      $v = $cl[0]
      $row = [Windows.Controls.StackPanel]::new(); $row.Orientation = 'Horizontal'; $row.Margin = [Windows.Thickness]::new(0, 1, 0, 1)
      $hex = if ($v.level -eq 'calm') { $Dark.calm } else { $Dark[$v.level] }
      $e = [Windows.Shapes.Ellipse]::new(); $e.Width = 7; $e.Height = 7; $e.Margin = [Windows.Thickness]::new(0, 0, 6, 0); $e.VerticalAlignment = 'Center'
      if ($v.unknown) { $e.Stroke = Get-Brush $hex; $e.StrokeThickness = 1.4 } else { $e.Fill = Get-Brush $hex }
      [void]$row.Children.Add($e)
      $tb = [Windows.Controls.TextBlock]::new(); $tb.FontSize = 11; $tb.Foreground = Get-Brush '#F5F7FA'
      if ($charts) {
        $tb.Text = $v.title; $tb.Width = 130; $tb.TextTrimming = 'CharacterEllipsis'
        [void]$row.Children.Add($tb)
        $bar = [Windows.Controls.Grid]::new(); $bar.Width = 80; $bar.Height = 4; $bar.Margin = [Windows.Thickness]::new(0, 0, 8, 0); $bar.VerticalAlignment = 'Center'
        $bg = [Windows.Shapes.Rectangle]::new(); $bg.Fill = Get-Brush '#FFFFFF' 0.12; $bg.RadiusX = 2; $bg.RadiusY = 2
        $fg = [Windows.Shapes.Rectangle]::new(); $fg.Fill = Get-Brush $hex; $fg.RadiusX = 2; $fg.RadiusY = 2; $fg.HorizontalAlignment = 'Left'; $fg.Width = [Math]::Max(2, 80 * $v.fill)
        [void]$bar.Children.Add($bg); [void]$bar.Children.Add($fg)
        [void]$row.Children.Add($bar)
        $tg = [Windows.Controls.TextBlock]::new(); $tg.FontSize = 10.5; $tg.Foreground = Get-Brush '#8A93A0'
        $tg.Text = (@($v.short) + $cl[1]) -join " $Dot "
        [void]$row.Children.Add($tg)
      } else {
        $tb.Text = '{0}  {1}' -f $v.title, $v.text
        [void]$row.Children.Add($tb)
        if ($cl[1].Count -gt 0) { $tg = [Windows.Controls.TextBlock]::new(); $tg.FontSize = 10.5; $tg.Foreground = Get-Brush '#8A93A0'; $tg.Text = '  ' + ($cl[1] -join " $Dot "); [void]$row.Children.Add($tg) }
      }
      [void]$ui.ChatList.Children.Add($row)
    }
  }
  $foot = @()
  foreach ($o in $others) { $foot += '{0} {1}%' -f $o.label, [int][Math]::Round([double]$o.usedPct) }
  if (-not $d -and $src.Error) { $foot += "Observatory not answering: $($src.Error)" }
  elseif (-not $d) { $foot += 'waiting for Observatory' }
  elseif ($stale) { $foot += 'reading is old; Observatory has not checked Claude recently' }
  else { $foot += 'checked {0} via Observatory' -f ([datetime]::Parse($d.observedAt, $Inv, [Globalization.DateTimeStyles]'AdjustToUniversal,AssumeUniversal').ToLocalTime().ToString('h:mm tt', $Inv)) }
  if ((Test-Feat 'chatStates') -and $src.EventsError) { $foot += 'chat states limited: Observatory not answering' }
  if ($state.look -eq 'garden') { $foot += 'turns today {0}' -f $state.turns.count }
  $foot += 'regular chats and project threads: no reading'
  if ($src.Note) { $foot += $src.Note }
  $ui.LineFoot.Text = $foot -join '  |  '
  $tip = @($l5[0], $l5[1], $l7[0], $l7[1]) + @($chatLines | ForEach-Object { ('{0}  {1}  {2}' -f $_[0].title, $_[0].text, ($_[1] -join ', ')).Trim() }) + $foot
  $tipText = ($tip | Where-Object { $_ }) -join [Environment]::NewLine
  if ($tipText -ne $script:LastTip) { $ui.Orb.ToolTip = $tipText; $script:LastTip = $tipText }

  # What the background reader should fetch.
  $sync.WantChats = (Test-Feat 'chatDots') -or (Test-Feat 'chatStates') -or (Test-Feat 'handoffCue') -or (Test-Feat 'companion') -or $state.centre -eq 'chat' -or $state.look -eq 'snow'
  $sync.WantEvents = (Test-Feat 'chatStates') -or (Test-Feat 'sounds') -or (Test-Feat 'companion') -or (Test-Feat 'visitors') -or $state.look -eq 'sky' -or $state.look -eq 'garden'
  $sync.WantHistory = Test-Feat 'panelCharts'

  $weatherLvl = if ($stale -or -not $d) { 'idle' } elseif ($usedUp) { 'usedup' } else { $worst }
  $script:R = @{ five = $five; seven = $seven; stale = $stale; worst = $worst; weather = $weatherLvl; usedUp = $usedUp; views = $views; askers = $askers; asks = $asks
                 fullest = $fullest; ctxMax = $ctxMax; urgent = $urgent; fx = @($fx); now = $now; haveData = [bool]$d
                 working = @($views | Where-Object { $_.state -eq 'working' }).Count; finishedRecent = @($views | Where-Object { $_.state -eq 'finished' }) }
  $s5 = if ($five) { '{0}%' -f [int]$five.used } else { '-' }
  $s7 = if ($seven) { '{0}%' -f [int]$seven.used } else { '-' }
  $feats = ($FeatureIds | Where-Object { Test-On $_ }) -join ','
  $script:Summary = '5h={0} 7d={1} level={2} stale={3} pulse={4} look={5} chats={6} asks={7} ctxMax={8}% feats={9}' -f $s5, $s7, $worst, $stale, $script:Pulsing, $state.look, $views.Count, $asks, $ctxMax, $feats
}

# Effects: layers around the orb, edges, moments, sounds, panel charts and the Switches tab.
. (Join-Path $script:Dir 'effects.ps1')

# ---------- placement, topmost, evidence ----------
$script:Hwnd = [IntPtr]::Zero
$script:HideUntil = [datetime]::MinValue
$SystemShell = @('ShellExperienceHost', 'StartMenuExperienceHost', 'SearchHost', 'SearchApp', 'TextInputHost', 'LockApp', 'ShellHost')
function Get-OrbWidth { 96 * $ui.Scale.ScaleX }
function Get-Dpi {
  $src = [Windows.PresentationSource]::FromVisual($win)
  if ($src) { $m = $src.CompositionTarget.TransformToDevice; return @($m.M11, $m.M22) }
  @(1.0, 1.0)
}
function Get-ScreenBox {
  $tl = $win.PointToScreen([Windows.Point]::new(0, 0))
  $m = Get-Dpi
  $orbX = [int]($tl.X + ((Get-OrbLeft) - $win.Left) * $m[0])
  $orbY = [int]($tl.Y + ((Get-OrbTop) - $win.Top) * $m[1])
  @{ X = [int]$tl.X; Y = [int]$tl.Y; W = [int]($win.ActualWidth * $m[0]); H = [int]($win.ActualHeight * $m[1]); OrbX = $orbX; OrbY = $orbY; OrbW = [int]((Get-OrbWidth) * $m[0]) }
}
function Test-OnTop {
  # The window the user would actually see at the orb's centre: ours, or something covering it?
  if ($script:Fullscreen -and -not $win.IsVisible) { return 'hidden(fullscreen)' }
  if ($script:Hwnd -eq [IntPtr]::Zero -or -not $win.IsVisible) { return 'hidden' }
  $b = Get-ScreenBox
  $hit = [PaceOrb.Win]::WindowFromPoint([PaceOrb.Win+POINT]::new($b.OrbX + [int]($b.OrbW / 2), $b.OrbY + [int]($b.OrbW / 2)))
  $top = [PaceOrb.Win]::GetAncestor($hit, 2)
  if ($top -eq $script:Hwnd) { return 'yes' }
  $who = 'unknown'; $pn = ''
  try {
    $procId = [uint32]0; [void][PaceOrb.Win]::GetWindowThreadProcessId($top, [ref]$procId)
    $cls = New-Object System.Text.StringBuilder 128; [void][PaceOrb.Win]::GetClassName($top, $cls, 128)
    $pn = try { (Get-Process -Id $procId -ErrorAction Stop).ProcessName } catch { "pid$procId" }
    $who = '{0}/{1}' -f $pn, $cls.ToString()
  } catch { }
  # Windows shell flyouts and toasts sit above every topmost window by design.
  if ($SystemShell -contains $pn) { return 'covered(system:' + ($who -replace '\s', '_') + ')' }
  'covered(' + ($who -replace '\s', '_') + ')'
}
function Set-TopMost {
  if ($script:Hwnd -ne [IntPtr]::Zero -and $win.IsVisible -and -not $menu.IsOpen) {
    [void][PaceOrb.Win]::SetWindowPos($script:Hwnd, [IntPtr](-1), 0, 0, 0, 0, 0x0013)
    Set-LayerOrder
  }
}
function Save-Shot {
  if (-not $state.evidenceUntil -or -not $win.IsVisible) { return }
  if ((Get-Date) -gt [datetime]::Parse($state.evidenceUntil)) { return }
  try {
    $dir = Join-Path $script:LogDir 'pace-orb-shots'
    New-Item -ItemType Directory -Force -Path $dir | Out-Null
    $b = Get-ScreenBox; $pad = 150
    $bmp = New-Object System.Drawing.Bitmap ($b.W + 2 * $pad), ($b.H + 2 * $pad)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.CopyFromScreen($b.X - $pad, $b.Y - $pad, 0, 0, $bmp.Size)
    $g.Dispose()
    $bmp.Save((Join-Path $dir ('{0}.png' -f (Get-Date -Format 'yyyyMMdd-HHmm'))), [System.Drawing.Imaging.ImageFormat]::Png)
    $bmp.Dispose()
  } catch { Write-OrbLog "shot failed: $($_.Exception.Message)" }
}
$script:CpuPct = 0.0
function Write-Heartbeat([string]$why) {
  $box = if ($win.IsVisible) { $b = Get-ScreenBox; '{0},{1} {2}x{3}' -f $b.X, $b.Y, $b.W, $b.H } else { '-' }
  $ex = if ($script:Hwnd -ne [IntPtr]::Zero) { [PaceOrb.Win]::GetWindowLong($script:Hwnd, -20) } else { 0 }
  $err = if ($sync.Error) { " error=`"$($sync.Error)`"" } else { '' }
  $ws = [int]((Get-Process -Id $PID).WorkingSet64 / 1MB)
  $layers = (Get-LayerNames) -join ','; if (-not $layers) { $layers = '-' }
  $trim = if ($script:Trimmed.Count -gt 0) { ' trimmed=' + (@($script:Trimmed.Keys) -join ',') } else { '' }
  $off = if ($script:EffectOff.Count -gt 0) { ' effectsOff=' + (@($script:EffectOff.Keys) -join ',') } else { '' }
  Write-OrbLog ('{0} v{1} pid={2} visible={3} topmostFlag={4} onTop={5} box={6} {7} layers={8} cpu={9}% ws={10} err={11} fs={12} batt={13}{14}{15}{16}' -f `
    $why, $OrbVersion, $PID, $win.IsVisible, (($ex -band 0x8) -ne 0), (Test-OnTop), $box, $script:Summary, $layers, $script:CpuPct.ToString('0.0', $Inv), $ws, $script:ErrCount,
    [int]$script:Fullscreen, [int]$script:OnBattery, $trim, $off, $err)
}

$wa = [Windows.SystemParameters]::WorkArea
$vs = @{ L = [Windows.SystemParameters]::VirtualScreenLeft; T = [Windows.SystemParameters]::VirtualScreenTop
         R = [Windows.SystemParameters]::VirtualScreenLeft + [Windows.SystemParameters]::VirtualScreenWidth
         B = [Windows.SystemParameters]::VirtualScreenTop + [Windows.SystemParameters]::VirtualScreenHeight }
function Set-ScaleFromState {
  $scale = [double]$state.scale; if ($scale -lt 0.6 -or $scale -gt 2) { $scale = 1.0 }
  $ui.Scale.ScaleX = $scale; $ui.Scale.ScaleY = $scale
}
Set-ScaleFromState
$left = $state.left; $top = $state.top
if ($null -eq $left -or $left -lt $vs.L -or $left -gt ($vs.R - 40) -or $top -lt $vs.T -or $top -gt ($vs.B - 40)) {
  $left = $wa.Right - (Get-OrbWidth) - 6; $top = $wa.Bottom - (Get-OrbWidth) - 6
}
$state.left = [double]$left; $state.top = [double]$top
if ($state.expanded) { $ui.Panel.Visibility = 'Visible' }

# $state.left/top is where the orb itself sits. With the panel open, the panel goes on the
# side of the orb with more room, and grows up or down so it never runs off the screen.
function Set-Placement {
  $open = $ui.Panel.Visibility -eq 'Visible'
  $midX = [Windows.SystemParameters]::VirtualScreenLeft + [Windows.SystemParameters]::VirtualScreenWidth / 2
  $midY = [Windows.SystemParameters]::VirtualScreenTop + [Windows.SystemParameters]::VirtualScreenHeight / 2
  $ow = Get-OrbWidth
  $flip = $open -and ($state.left + $ow / 2 -gt $midX)
  $up = $open -and ($state.top + $ow / 2 -gt $midY)
  $ui.Root.FlowDirection = if ($flip) { 'RightToLeft' } else { 'LeftToRight' }
  $va = if ($up) { 'Bottom' } else { 'Top' }
  $ui.Orb.VerticalAlignment = $va; $ui.Panel.VerticalAlignment = $va
  $w = if ($win.ActualWidth -gt 0) { $win.ActualWidth } else { $ow }
  $h = if ($win.ActualHeight -gt 0) { $win.ActualHeight } else { $ow }
  $win.Left = if ($flip) { $state.left - ($w - $ow) } else { $state.left }
  $win.Top = if ($up) { $state.top - ($h - $ow) } else { $state.top }
  Move-Layers
}
function Get-OrbLeft { if ($ui.Root.FlowDirection -eq 'RightToLeft') { $win.Left + ($win.ActualWidth - (Get-OrbWidth)) } else { $win.Left } }
function Get-OrbTop { if ($ui.Orb.VerticalAlignment -eq 'Bottom') { $win.Top + ($win.ActualHeight - (Get-OrbWidth)) } else { $win.Top } }
function Test-Bounds {
  # Monitor unplugged or resolution changed: pull the orb back on screen.
  $r = [Windows.SystemParameters]::VirtualScreenLeft + [Windows.SystemParameters]::VirtualScreenWidth
  $bt = [Windows.SystemParameters]::VirtualScreenTop + [Windows.SystemParameters]::VirtualScreenHeight
  if ($state.left -gt $r - 40 -or $state.top -gt $bt - 40 -or $state.left -lt [Windows.SystemParameters]::VirtualScreenLeft - 20 -or $state.top -lt [Windows.SystemParameters]::VirtualScreenTop - 20) {
    $w2 = [Windows.SystemParameters]::WorkArea
    $state.left = $w2.Right - (Get-OrbWidth) - 6; $state.top = $w2.Bottom - (Get-OrbWidth) - 6
    Set-Placement; Save-State; Write-Heartbeat 'moved-back-on-screen'
  }
}

$win.Add_SourceInitialized({
  $script:Hwnd = (New-Object Windows.Interop.WindowInteropHelper $win).Handle
  # Tool window: no Alt-Tab entry.
  $ex = [PaceOrb.Win]::GetWindowLong($script:Hwnd, -20)
  [void][PaceOrb.Win]::SetWindowLong($script:Hwnd, -20, ($ex -bor 0x80))
})

# ---------- applying changes ----------
function Invoke-Change([string]$what) {
  Save-State
  Set-ScaleFromState
  if ($script:Look -ne $state.look) { Start-LookFade; Set-Look }
  $script:SceneKey = ''; $script:DotKey = ''; $script:ChatRowsKey = ''; $script:WeatherKey = ''
  Update-Orb
  Update-Effects
  Update-SwitchTab
  Set-Placement
  Write-OrbLog "changed $what"
}
function Step-Look([int]$dir) {
  $i = [Array]::IndexOf($LookIds, $state.look)
  $state.look = $LookIds[(($i + $dir) % $LookIds.Count + $LookIds.Count) % $LookIds.Count]
  Invoke-Change "look=$($state.look)"
  Show-Label $LookNames[$state.look]
}
function Set-Tab([string]$tab) {
  $state.panelTab = $tab
  $onB = Get-Brush '#F5F7FA'; $offB = Get-Brush '#8A93A0'
  $ui.PageRead.Visibility = if ($tab -eq 'readings') { 'Visible' } else { 'Collapsed' }
  $ui.PageSw.Visibility = if ($tab -eq 'switches') { 'Visible' } else { 'Collapsed' }
  $ui.TabRead.BorderBrush = if ($tab -eq 'readings') { $onB } else { Get-Brush '#000000' 0 }
  $ui.TabSw.BorderBrush = if ($tab -eq 'switches') { $onB } else { Get-Brush '#000000' 0 }
  $ui.TabReadText.Foreground = if ($tab -eq 'readings') { $onB } else { $offB }
  $ui.TabSwText.Foreground = if ($tab -eq 'switches') { $onB } else { $offB }
  if ($tab -eq 'switches') { Update-SwitchTab -Force }
}
$ui.TabRead.Add_MouseLeftButtonUp({ Set-Tab 'readings'; Save-State })
$ui.TabSw.Add_MouseLeftButtonUp({ Set-Tab 'switches'; Save-State })

# Click toggles the panel, drag moves.
$ui.Orb.Add_MouseLeftButtonDown({
  param($s, $e)
  $l0 = $win.Left; $t0 = $win.Top
  try { $win.DragMove() } catch {}
  if ([Math]::Abs($win.Left - $l0) -lt 3 -and [Math]::Abs($win.Top - $t0) -lt 3) {
    $open = $ui.Panel.Visibility -ne 'Visible'
    $ui.Panel.Visibility = if ($open) { 'Visible' } else { 'Collapsed' }
    $state.expanded = $open
    if ($open) { Start-PanelSlide }
    Invoke-Effect 'ripple' { Start-Ripple }
  } else {
    $state.left = Get-OrbLeft; $state.top = Get-OrbTop
  }
  Save-State
  Set-Placement
})
$ui.Orb.Add_MouseWheel({ param($s, $e) if ($e.Delta -lt 0) { Step-Look 1 } else { Step-Look -1 }; $e.Handled = $true })
$ui.Orb.Add_MouseDown({
  param($s, $e)
  if ($e.ChangedButton -eq [Windows.Input.MouseButton]::Middle) {
    $i = [Array]::IndexOf($CentreIds, $state.centre)
    $state.centre = $CentreIds[($i + 1) % $CentreIds.Count]
    Invoke-Change "centre=$($state.centre)"
    Show-Label ('Centre: ' + $CentreNames[$state.centre])
  }
})
$win.Add_SizeChanged({ Set-Placement })
$win.Add_LocationChanged({ Move-Layers })

# ---------- right-click menu ----------
$menu = [Windows.Controls.ContextMenu]::new()
function New-MI([string]$header, [scriptblock]$onClick, $tag = $null, [switch]$Check) {
  $i = [Windows.Controls.MenuItem]::new(); $i.Header = $header
  if ($null -ne $tag) { $i.Tag = $tag }
  if ($Check) { $i.IsCheckable = $true; $i.StaysOpenOnClick = $true }
  if ($onClick) { $i.Add_Click($onClick) }
  $i
}
[void]$menu.Items.Add((New-MI 'Refresh now' { try { $r = [System.Net.WebRequest]::Create($sync.Base + '/api/limits/refresh?tool=claude'); $r.Method = 'POST'; $r.Proxy = $null; $r.ContentLength = 0; $r.Timeout = 60000; [void]$r.BeginGetResponse($null, $null) } catch {}; $sync.Force = $true }))
$miLook = New-MI 'Look'
foreach ($id in $LookIds) { [void]$miLook.Items.Add((New-MI $LookNames[$id] { param($s, $e) $state.look = [string]$s.Tag; Invoke-Change "look=$($state.look)"; Show-Label $LookNames[$state.look] } $id)) }
[void]$menu.Items.Add($miLook)
$miCentre = New-MI 'Centre shows'
foreach ($id in $CentreIds) { [void]$miCentre.Items.Add((New-MI $CentreNames[$id] { param($s, $e) $state.centre = [string]$s.Tag; Invoke-Change "centre=$($state.centre)" } $id)) }
[void]$menu.Items.Add($miCentre)
$miPreset = New-MI 'Preset'
foreach ($p in $PresetIds) { [void]$miPreset.Items.Add((New-MI $PresetNames[$p] { param($s, $e) $state.features = Get-Preset ([string]$s.Tag); Invoke-Change "preset=$($s.Tag)" } $p)) }
[void]$menu.Items.Add($miPreset)
[void]$menu.Items.Add([Windows.Controls.Separator]::new())
$featItems = @{}
$groupItems = @{}
foreach ($g in @('Orb', 'Chats', 'Effects', 'Behaviour')) { $groupItems[$g] = New-MI $g; [void]$menu.Items.Add($groupItems[$g]) }
foreach ($fd in $FeatureDefs) {
  $mi = New-MI $fd[1] { param($s, $e) $state.features[[string]$s.Tag] = [bool]$s.IsChecked; Invoke-Change ('{0}={1}' -f $s.Tag, $s.IsChecked) } $fd[0] -Check
  $featItems[$fd[0]] = $mi
  [void]$groupItems[$fd[2]].Items.Add($mi)
  if ($fd[0] -eq 'edgeGlow') {
    $miEdge = New-MI 'Edge glow: on changes | always' { param($s, $e) $state.edgeMode = if ($state.edgeMode -eq 'always') { 'changes' } else { 'always' }; Invoke-Change "edgeMode=$($state.edgeMode)" }
    $miEdge.StaysOpenOnClick = $true
    [void]$groupItems['Effects'].Items.Add($miEdge)
  }
}
[void]$menu.Items.Add([Windows.Controls.Separator]::new())
$miSize = New-MI 'Size'
foreach ($sz in @(@('Small', 0.8), @('Normal', 1.0), @('Large', 1.3))) {
  [void]$miSize.Items.Add((New-MI $sz[0] { param($s, $e) $state.scale = [double]$s.Tag; Invoke-Change "size=$($s.Tag)" } $sz[1]))
}
[void]$menu.Items.Add($miSize)
[void]$menu.Items.Add((New-MI 'Hide for 1 hour' { $script:HideUntil = (Get-Date).AddHours(1); Hide-All 'hidden-by-user' }))
[void]$menu.Items.Add((New-MI 'Open Observatory' { if (Test-Path $sync.Exe) { Start-Process -FilePath $sync.Exe } else { Start-Process ($sync.Base + '/') } }))
[void]$menu.Items.Add((New-MI 'Exit (starts again at sign-in)' { $script:ExitCode = 0; $win.Close() }))
function Get-PresetName {
  foreach ($p in $PresetIds) {
    $pf = Get-Preset $p; $same = $true
    foreach ($id in $FeatureIds) { if ([bool]$pf[$id] -ne (Test-Feat $id)) { $same = $false } }
    if ($same) { return $p }
  }
  'custom'
}
$menu.Add_Opened({
  foreach ($k in $featItems.Keys) {
    $featItems[$k].IsChecked = Test-Feat $k
    $featItems[$k].Header = $FeatureNames[$k] + $(if ($script:EffectOff.ContainsKey($k)) { ' (off after an error)' } elseif ($k -eq 'desktopWeather' -and $checks.desktopWeatherBlocked) { ' (failed its CPU check)' } else { '' })
  }
  $miEdge.Header = 'Edge glow mode: ' + $(if ($state.edgeMode -eq 'always') { 'always' } else { 'on changes' })
  $miLook.Header = 'Look: ' + $LookNames[$state.look]
  foreach ($i in $miLook.Items) { $i.IsChecked = ([string]$i.Tag -eq $state.look) }
  $miCentre.Header = 'Centre shows: ' + $CentreNames[$state.centre]
  foreach ($i in $miCentre.Items) { $i.IsChecked = ([string]$i.Tag -eq $state.centre) }
  $cur = Get-PresetName
  $miPreset.Header = 'Preset: ' + $(if ($PresetNames.ContainsKey($cur)) { $PresetNames[$cur] } else { 'Custom' })
  foreach ($i in $miPreset.Items) { $i.IsChecked = ([string]$i.Tag -eq $cur) }
  $miSize.Header = 'Size: ' + $(switch ([double]$state.scale) { 0.8 { 'Small' } 1.3 { 'Large' } default { 'Normal' } })
  foreach ($i in $miSize.Items) { $i.IsChecked = ([double]$i.Tag -eq [double]$state.scale) }
})
$ui.Orb.ContextMenu = $menu
Set-Tab $state.panelTab

# ---------- self-test: render every look and state to PNGs ----------
if ($SelfTest) {
  Invoke-SelfTest
  exit $script:Fails
}

# ---------- timers ----------
# 1 s: redraw. 2 s: state file changed outside (-Set). 5 s: topmost, bounds, full-screen, self-reload.
# 60 s: governor, battery. 5 min: heartbeat. 30 min: evidence shot.
$script:Ticks = 0
$script:ExitCode = 1
$script:PartStamps = @{}
foreach ($p in $script:Parts) { if (Test-Path $p) { $script:PartStamps[$p] = (Get-Item $p).LastWriteTimeUtc } }
$script:PendingKey = $null; $script:PendingSince = $null; $script:ParseWarned = $null
function Test-SelfUpdate {
  if (-not (Test-Feat 'autoReload')) { return }
  $changed = @(); $key = ''
  foreach ($p in $script:Parts) { if (Test-Path $p) { $st = (Get-Item $p).LastWriteTimeUtc; $key += $st.Ticks; if ($st -ne $script:PartStamps[$p]) { $changed += $p } } }
  if ($changed.Count -eq 0) { $script:PendingKey = $null; return }
  if ($script:PendingKey -ne $key) { $script:PendingKey = $key; $script:PendingSince = [datetime]::UtcNow; return }
  if (([datetime]::UtcNow - $script:PendingSince).TotalSeconds -lt 3) { return }
  foreach ($p in $script:Parts) {
    if (-not (Test-Path $p)) { continue }
    $tokens = $null; $errs = $null
    [void][System.Management.Automation.Language.Parser]::ParseFile($p, [ref]$tokens, [ref]$errs)
    if ($errs -and $errs.Count -gt 0) {
      if ($script:ParseWarned -ne $key) { Write-OrbLog ('update has parse errors, staying on the old version: {0} {1} (line {2})' -f (Split-Path $p -Leaf), $errs[0].Message, $errs[0].Extent.StartLineNumber); $script:ParseWarned = $key }
      return
    }
  }
  Write-OrbLog 'reloading'
  Save-State
  if (-not $Child) { Start-Process -FilePath $script:PsExe -ArgumentList (Get-LaunchArgs -AsReload) -WindowStyle Hidden }
  $script:ExitCode = 3
  $win.Close()
}
function Test-StateFile {
  if (-not (Test-Path $script:StatePath)) { return }
  $stamp = (Get-Item $script:StatePath).LastWriteTimeUtc
  if ($stamp -eq $script:StateStamp) { return }
  $script:StateStamp = $stamp
  $fresh = Read-State
  foreach ($k in @('look', 'centre', 'scale', 'features', 'edgeMode')) { $state[$k] = $fresh[$k] }
  $script:SceneKey = ''; $script:DotKey = ''; $script:ChatRowsKey = ''; $script:WeatherKey = ''
  Set-ScaleFromState; Update-Orb; Update-Effects; Update-SwitchTab; Set-Placement
  Write-OrbLog 'state file changed outside, applied'
}
$timer = New-Object Windows.Threading.DispatcherTimer
$timer.Interval = [TimeSpan]::FromSeconds(1)
$timer.Add_Tick({
  try {
    $script:Ticks++
    if (-not $win.IsVisible -and -not $script:Fullscreen -and (Get-Date) -ge $script:HideUntil) { Show-All 'shown-again' }
    Update-Orb
  } catch { $script:ErrCount++; if ($script:Ticks % 60 -eq 0 -or $script:Ticks -lt 5) { Write-OrbLog "tick error: $($_.Exception.Message) @ line $($_.InvocationInfo.ScriptLineNumber)" } }
  try { Update-Effects } catch { Write-OrbLog "effects error: $($_.Exception.Message)" }
  try {
    if ($script:Ticks % 2 -eq 0) { Test-StateFile }
    if ($script:Ticks % 5 -eq 0) { Set-TopMost; Test-Bounds; Test-Fullscreen; Test-SelfUpdate }
    if ($script:Ticks % 60 -eq 7) { Test-Governor; Test-Battery }
    if ($script:Ticks % 300 -eq 3) { Write-Heartbeat 'heartbeat' }
    if ($script:Ticks % 1800 -eq 20) { Save-Shot }
  } catch { if ($script:Ticks % 60 -eq 0) { Write-OrbLog "timer error: $($_.Exception.Message) @ line $($_.InvocationInfo.ScriptLineNumber)" } }
})
$win.Add_ContentRendered({ Set-Look; Update-Orb; Update-Effects; Set-Placement; Test-Battery; Write-Heartbeat $(if ($Reloaded) { 'started (reloaded)' } elseif ($Child) { 'started (guarded)' } else { 'started' }); $timer.Start() })
$win.Add_Closed({ $timer.Stop(); $sync.Stop = $true; Close-Layers; Save-State; Write-OrbLog "exit pid=$PID code=$($script:ExitCode)" })

Save-State
Set-Placement
[void]$win.ShowDialog()
$sync.Stop = $true
try { $worker.EndInvoke($workerHandle) } catch {}
$worker.Dispose(); $rs.Close()
$script:Mutex.ReleaseMutex()
exit $script:ExitCode
