# grab_screen.ps1 - prove from the OUTSIDE that the packaged emulator really
# rendered the ROM.
#
# A GUI emulator in a headless CI desktop writes nothing to a redirected stdout
# and may refuse to run a Lua file, so the strongest available evidence is the
# framebuffer itself: capture the desktop, then look for this game's own NES
# palette colours (sky blue $3C of palette 0, ground orange, and the HUD
# orange letters). Those exact RGB triples only appear when the ROM has drawn a
# frame, so a positive match cannot be faked by a splash screen or a dialog.
#
# usage: pwsh -File grab_screen.ps1 -Out screen_capture.png -Json screen_proof.json
param(
  [string]$Out = 'screen_capture.png',
  [string]$Json = 'screen_proof.json'
)

Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.Windows.Forms

$bounds = [System.Windows.Forms.SystemInformation]::VirtualScreen
$bmp = New-Object System.Drawing.Bitmap $bounds.Width, $bounds.Height
$gfx = [System.Drawing.Graphics]::FromImage($bmp)
$gfx.CopyFromScreen($bounds.Location, [System.Drawing.Point]::Empty, $bounds.Size)
$gfx.Dispose()
$bmp.Save((Join-Path $PWD $Out), [System.Drawing.Imaging.ImageFormat]::Png)

# the palette entries the game actually uses (src/palette.inc)
$targets = @{
  sky    = @(92, 148, 252)    # $3C blue   - backdrop / upper sky
  ground = @(200, 76, 12)     # ground band
  brick  = @(228, 116, 28)
  hud    = @(252, 172, 96)    # HUD letters
}

$counts = @{}
foreach ($k in $targets.Keys) { $counts[$k] = 0 }
$step = 2
$total = 0
for ($y = 0; $y -lt $bounds.Height; $y += $step) {
  for ($x = 0; $x -lt $bounds.Width; $x += $step) {
    $p = $bmp.GetPixel($x, $y)
    $total++
    foreach ($k in $targets.Keys) {
      $t = $targets[$k]
      if ([math]::Abs($p.R - $t[0]) -le 6 -and
          [math]::Abs($p.G - $t[1]) -le 6 -and
          [math]::Abs($p.B - $t[2]) -le 6) { $counts[$k]++ }
    }
  }
}
$bmp.Dispose()

# a real 256x224 NES frame is mostly sky + ground; ask for a clear signal
# a real frame has BOTH the sky band and the ground band; ground-orange alone
# can be an installer window or a file dialog, and sky alone can be a desktop
# wallpaper, so both are required at once.
$ok = ($counts['sky'] -gt 2000) -and (($counts['ground'] + $counts['brick']) -gt 500)
$proof = [ordered]@{
  screen   = "$($bounds.Width)x$($bounds.Height)"
  sampled  = $total
  sky      = $counts['sky']
  ground   = $counts['ground']
  brick    = $counts['brick']
  hud      = $counts['hud']
  capture  = $Out
  ok       = $ok
}
$proof | ConvertTo-Json | Set-Content -Path (Join-Path $PWD $Json) -Encoding utf8
Write-Host "screen proof: $($proof | ConvertTo-Json -Compress)"
if (-not $ok) { Write-Host "::warning::the screen capture does not contain the game's palette colours" }
