#!/usr/bin/env pwsh
# verify-90hz.ps1 - read-only 90 Hz / accountless state check for a Quest 1.
#
# Nothing is written to the headset. Safe to run at any time.
#
#   .\verify-90hz.ps1
#   .\verify-90hz.ps1 -Adb "C:\Android\platform-tools\adb.exe" -Serial "192.168.1.50:5555"
#
# Requires adb on PATH (or -Adb), and root on the device for the panel-clock
# checks (Magisk su).

[CmdletBinding()]
param(
  [string]$Adb = "adb",
  [string]$Serial
)

$ErrorActionPreference = "Continue"
$script:Ok = 0; $script:Bad = 0; $script:Skip = 0

function Invoke-Adb {
  param([string[]]$Args)
  $full = @()
  if ($Serial) { $full += @("-s", $Serial) }
  $full += $Args
  try { & $Adb @full 2>$null } catch { $null }
}

function Get-Sh   { param([string]$Cmd) (Invoke-Adb @("shell", $Cmd)) -join "`n" }
function Get-Su   { param([string]$Cmd) (Invoke-Adb @("shell", "su -c '$Cmd'")) -join "`n" }

function Ok    { param($m) $script:Ok++;   Write-Host "  [ OK ] $m" }
function Bad   { param($m) $script:Bad++;  Write-Host "  [FAIL] $m" -ForegroundColor Red }
function Skip  { param($m) $script:Skip++; Write-Host "  [ -- ] $m" -ForegroundColor DarkGray }
function Note  { param($m) Write-Host "         $m" -ForegroundColor DarkGray }
function Head  { param($m) Write-Host ""; Write-Host "== $m" -ForegroundColor Cyan }

Write-Host "Quest 1 90 Hz verification"
Write-Host "adb: $Adb"

# ---------------------------------------------------------------- device
Head "0. device"
if ((Get-Sh "echo ok").Trim() -ne "ok") {
  Bad "no headset on adb - connect it (adb connect <ip>:5555)"
  Write-Host "`nCannot continue without a device."
  exit 1
}
Ok "adb reachable"

$build = (Get-Sh "getprop ro.build.version.incremental").Trim()
if ($build -eq "49845030443200410") { Ok "firmware: $build (v50, final)" }
else { Bad "firmware: '$build' - these patches target 49845030443200410" }

$slot   = (Get-Sh "getprop ro.boot.slot_suffix").Trim()
$locked = (Get-Sh "getprop ro.boot.flash.locked").Trim()
$vbs    = (Get-Sh "getprop ro.boot.verifiedbootstate").Trim()
Ok "slot: $slot"
if ($locked -eq "0" -or $vbs -eq "orange") { Ok "bootloader: unlocked (locked=$locked, vbs=$vbs)" }
else { Bad "bootloader looks locked (locked=$locked, vbs=$vbs)" }

# ------------------------------------------------------------ refresh rate
Head "1. refresh-rate property"
$rate = (Get-Sh "getprop debug.oculus.refreshRate").Trim()
if ($rate -eq "90") { Ok "debug.oculus.refreshRate = 90" }
elseif (-not $rate) { Bad "debug.oculus.refreshRate unset - 90 Hz not applied (or stock slot)" }
else { Bad "debug.oculus.refreshRate = $rate" }

# ------------------------------------------------------------ display modes
Head "2. display modes"
$modes = ((Get-Sh "dumpsys display | grep -oE 'fps=[0-9.]+' | sort -u") -split "`n" |
          Where-Object { $_.Trim() } | ForEach-Object { $_.Trim() }) -join " "
if ($modes -match "fps=90" -and $modes -notmatch "fps=72") { Ok "single 90 Hz mode: $modes" }
elseif ($modes -match "fps=90") { Bad "90 present but 72 still listed: $modes" }
else { Bad "no 90 Hz mode: $(if ($modes) { $modes } else { '<none>' })" }

# ------------------------------------------------------------- panel clock
Head "3. panel clock vs composer (needs root)"
$pclk   = (Get-Su "cat /sys/kernel/debug/clk/pclk0_clk_src/rate").Trim()
$bitclk = (Get-Sh "cat /sys/class/graphics/fb0/dynamic_bitclk").Trim()
if (-not $pclk) { Skip "panel pclk unreadable - grant su (Magisk > Superuser > Shell > Grant)" }
elseif (-not $bitclk) { Skip "dynamic_bitclk unreadable" }
else {
  $want = [int64]$bitclk / 6
  $p    = [int64]$pclk
  $diff = [Math]::Abs($want - $p)
  $tol  = [int64]($want / 100)
  Note "pclk0_clk_src   $pclk Hz"
  Note "dynamic_bitclk  $bitclk Hz  /6 = $want"
  if ($diff -le $tol) { Ok "panel clock matches composer (delta $diff Hz)" }
  else { Bad "panel clock mismatch, delta $diff Hz - sleep/wake once, then recheck" }
}

# -------------------------------------------------------------- module log
Head "4. module log"
$log = Get-Su "tail -5 /data/adb/q1_90hz.log"
if (-not $log.Trim()) { Skip "no /data/adb/q1_90hz.log - vd90hz module not installed" }
else {
  $log.Trim() -split "`n" | ForEach-Object { Note $_ }
  if ($log -match "panel clock resynced for 90") { Ok "log reports: panel clock resynced for 90" }
  elseif ($log -match "already correct") { Ok "log reports: panel clock already correct" }
  else { Bad "log has no successful resync line" }
}

# ---------------------------------------------------------------- frames
Head "5. frames (last 60 logcat samples)"
$fps = Get-Sh "logcat -d | grep -oE 'FPS=[0-9]+/[0-9]+' | tail -60 | sort | uniq -c | sort -rn"
if (-not $fps.Trim()) { Skip "no FPS samples - run a VR app (Steam Link) for a minute first" }
else {
  $fps.Trim() -split "`n" | ForEach-Object { Note $_ }
  if ($fps -match "FPS=90/90") { Ok "presenting at 90/90" } else { Bad "no 90/90 samples" }
}
$stale = (Get-Sh "logcat -d | grep 'VrApi' | grep 'FPS=' | tail -5 | grep -oE 'Stale=[0-9]+'") -join " "
if ($stale.Trim()) { Note "recent $stale  (0 across samples = real unique frames)" }

# ------------------------------------------------------------ system sanity
Head "6. system sanity"
$enf = (Get-Sh "cat /sys/fs/selinux/enforce").Trim()
if ($enf -eq "1") { Ok "SELinux enforcing" } else { Bad "SELinux enforce='$enf' - should be 1" }

if ((Get-Sh "ip addr show wlan0") -match "inet ") { Ok "wlan0 has an address" }
else { Bad "wlan0 has no inet address" }

$wifi = Get-Sh "dumpsys wifi | grep mWifiInfo | head -1"
if ($wifi -match "Frequency: 5200") {
  $link = if ($wifi -match "Link speed: (\d+Mbps)") { $Matches[1] } else { "?" }
  $rssi = if ($wifi -match "RSSI: (-?\d+)")       { $Matches[1] } else { "?" }
  Ok "Wi-Fi 5200 MHz  $link  RSSI $rssi"
} elseif ($wifi -match "Frequency: (\d+)") {
  Bad "Wi-Fi on $($Matches[1]) MHz - 2.4 GHz, expect a slow stream"
} else { Skip "Wi-Fi band not reported" }

$uid = Get-Su "id"
if ($uid -match "uid=0") { Ok "root available (su -> uid=0)" }
else { Bad "su not available - no root" }

# --------------------------------------------------------------- guardian
Head "7. Guardian (optional)"
$allow = (Get-Su "oculuspreferences --getc first_time_nux_allow_guardian").Trim()
$done  = (Get-Su "oculuspreferences --getc first_time_nux_guardian_setup_complete").Trim()
if ($allow -eq "true") { Ok "first_time_nux_allow_guardian = true" }
else { Skip "first_time_nux_allow_guardian = '$allow' - see docs/06-guardian.md" }
if ($done -eq "true") { Ok "first_time_nux_guardian_setup_complete = true" }
else { Skip "guardian_setup_complete = '$done' - run scripts/guardian-setup.sh" }

# ---------------------------------------------------------------- summary
Write-Host ""
Write-Host "== summary" -ForegroundColor Cyan
Write-Host "  ok: $script:Ok   fail: $script:Bad   skipped: $script:Skip"
if ($script:Bad -eq 0) {
  Write-Host "  Look good. See docs/09-verification.md for what each check proves."
} else {
  Write-Host "  See docs/10-troubleshooting.md for the failing checks." -ForegroundColor Yellow
  exit 1
}
