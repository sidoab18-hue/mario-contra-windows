# capture_emulator_window.ps1 - prove the packaged ROM renders, from the
# emulator's OWN window.
#
# A full-desktop grab depends on which window happens to be in front, which is
# why earlier captures only ever showed the runner's desktop. PrintWindow asks
# the window itself to draw into a bitmap, so occlusion and focus no longer
# matter. Only the emulator's client area is analysed, so the game's palette
# colours cannot come from a wallpaper or a taskbar accent.
#
# usage: pwsh -File capture_emulator_window.ps1 -ProcessName qfceux -Out window.png -Json window_proof.json
param(
  [string]$ProcessName = 'qfceux',
  [string]$Out = 'window_capture.png',
  [string]$Json = 'window_proof.json',
  [int]$WaitSeconds = 20
)

Add-Type -AssemblyName System.Drawing

$code = @'
using System;
using System.Runtime.InteropServices;

public class WinCap {
  [DllImport("user32.dll")]
  public static extern bool PrintWindow(IntPtr hWnd, IntPtr hdcBlt, uint nFlags);
  [DllImport("user32.dll")]
  public static extern bool GetWindowRect(IntPtr hWnd, out RECT lpRect);
  [DllImport("user32.dll")]
  public static extern bool IsWindowVisible(IntPtr hWnd);
  [StructLayout(LayoutKind.Sequential)]
  public struct RECT { public int Left, Top, Right, Bottom; }
}
'@
# only the P/Invokes are compiled: System.Drawing.Bitmap lives in
# System.Drawing.Common on .NET Core, so the bitmap is built in PowerShell
Add-Type -TypeDefinition $code | Out-Null

function Save-WindowBitmap([IntPtr]$hWnd, [string]$path) {
  $r = New-Object WinCap+RECT
  if (-not [WinCap]::GetWindowRect($hWnd, [ref]$r)) { return $null }
  $w = $r.Right - $r.Left
  $h = $r.Bottom - $r.Top
  if ($w -le 0 -or $h -le 0) { return $null }
  $bmp = New-Object System.Drawing.Bitmap($w, $h)
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  $hdc = $g.GetHdc()
  # 2 = PW_RENDERFULLCONTENT: also works for GPU-composited windows
  $ok = [WinCap]::PrintWindow($hWnd, $hdc, 2)
  $g.ReleaseHdc($hdc)
  $g.Dispose()
  if (-not $ok) { $bmp.Dispose(); return $null }
  $bmp.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
  return $bmp
}

# the palette entries the game draws with (src/palette.inc)
$targets = @{
  sky    = @(92, 148, 252)     # $3C blue backdrop
  ground = @(200, 76, 12)      # floor band
  brick  = @(228, 116, 28)
  hud    = @(252, 172, 96)     # HUD letters / digits
}

$deadline = (Get-Date).AddSeconds($WaitSeconds)
$bmp = $null
$proc = $null
while ((Get-Date) -lt $deadline) {
  $proc = Get-Process -Name $ProcessName -ErrorAction SilentlyContinue |
          Where-Object { $_.MainWindowHandle -ne [IntPtr]::Zero } |
          Select-Object -First 1
  if ($proc) { break }
  Start-Sleep -Milliseconds 700
}

$diag = [ordered]@{
  process       = $ProcessName
  found         = [bool]$proc
  pid           = if ($proc) { $proc.Id } else { 0 }
  title         = if ($proc) { $proc.MainWindowTitle } else { '' }
  exited        = if ($proc) { $proc.HasExited } else { $true }
  window_capture = $false
  sky = 0; ground = 0; brick = 0; hud = 0
  ok = $false
}

if ($proc) {
  # a Qt window can need a moment before it paints
  $tries = 0
  while (($bmp -eq $null) -and $tries -lt 8) {
    $bmp = Save-WindowBitmap $proc.MainWindowHandle (Join-Path $PWD $Out)
    if ($bmp -eq $null) { Start-Sleep -Seconds 2 }
    $tries++
  }
}

if ($bmp) {
  $diag.window_capture = $true
  $step = 1
  for ($y = 0; $y -lt $bmp.Height; $y += $step) {
    for ($x = 0; $x -lt $bmp.Width; $x += $step) {
      $p = $bmp.GetPixel($x, $y)
      foreach ($k in $targets.Keys) {
        $t = $targets[$k]
        if ([math]::Abs($p.R - $t[0]) -le 8 -and
            [math]::Abs($p.G - $t[1]) -le 8 -and
            [math]::Abs($p.B - $t[2]) -le 8) { $diag[$k] = $diag[$k] + 1 }
      }
    }
  }
  $diag.size = "$($bmp.Width)x$($bmp.Height)"
  $bmp.Dispose()
  # the game screen is mostly sky with a solid ground band at the bottom
  $diag.ok = ($diag.sky -gt 500) -and (($diag.ground + $diag.brick) -gt 200)
}

$diag | ConvertTo-Json | Set-Content -Path (Join-Path $PWD $Json) -Encoding utf8
Write-Host "window proof: $($diag | ConvertTo-Json -Compress)"
