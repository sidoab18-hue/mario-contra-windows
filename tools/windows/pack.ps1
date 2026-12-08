<#
  pack.ps1 - builds every Windows artefact inside the GitHub runner.
    1. assembles the portable tree (rom + emulator + launcher + docs)
    2. verifies the ROM contract (tools/windows/verify_rom.py)
    3. zips the portable tree
    4. compiles the Inno Setup installer when iscc.exe is available
    5. writes sha256 of every packaged file into dist/verification.json
#>
param(
  [string]$Rom = "rom/mario-contra.nes",
  [string]$Version = $env:MC_VERSION,
  [string]$EmulatorDir = "emulator"
)
$ErrorActionPreference = "Stop"
if (-not $Version) { $Version = "0.1.0" }
Write-Host "packing mario-contra $Version for windows-x64"

New-Item -ItemType Directory -Force -Path dist/portable/rom, dist/portable/docs | Out-Null
Copy-Item $Rom dist/portable/rom/mario-contra.nes -Force
Copy-Item packaging/windows/run.bat dist/portable/run.bat -Force
Copy-Item packaging/windows/manifest.json dist/portable/manifest.json -Force
Copy-Item README.md dist/portable/docs/README.md -Force
if (Test-Path $EmulatorDir) {
  New-Item -ItemType Directory -Force -Path dist/portable/emulator | Out-Null
  Copy-Item "$EmulatorDir/*" dist/portable/emulator -Recurse -Force
} else {
  throw "emulator directory '$EmulatorDir' is missing: the package would be unplayable"
}

python tools/windows/verify_rom.py $Rom
if ($LASTEXITCODE -ne 0) { throw "ROM contract verification failed" }
Copy-Item verification.json dist/portable/verification.json -Force

Compress-Archive -Path dist/portable/* -DestinationPath "dist/mario-contra-$Version-win64.zip" -Force

# Inno Setup 6 is preinstalled on the windows runner; locate it explicitly.
$isccPath = $null
$cmd = Get-Command iscc.exe -ErrorAction SilentlyContinue
if ($cmd) { $isccPath = $cmd.Source }
if (-not $isccPath) {
  foreach ($c in @("${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe",
                   "$env:ProgramFiles\Inno Setup 6\ISCC.exe")) {
    if ($c -and (Test-Path -LiteralPath $c)) { $isccPath = $c }
  }
}
if ($isccPath) {
  Write-Host "compiling the installer with $isccPath"
  & $isccPath "/DMyAppVersion=$Version" "packaging/windows/installer.iss" | Out-Host
  if ($LASTEXITCODE -ne 0) { throw "Inno Setup compile failed" }
  $setup = Get-ChildItem dist -Filter '*setup*.exe' -ErrorAction SilentlyContinue
  if (-not $setup) { Write-Host "WARNING: compiler ran but no setup exe was emitted" }
  else { Write-Host "installer: $($setup[0].Name) $($setup[0].Length) bytes" }
} else {
  Write-Host "iscc.exe not found - installer skipped (zip + portable tree still shipped)"
}

$files = Get-ChildItem dist -Recurse -File | Where-Object { $_.Name -ne 'verification.json' }
$hashes = foreach ($f in $files) {
  [pscustomobject]@{
    path   = $f.FullName.Substring((Resolve-Path dist).Path.Length + 1).Replace('\', '/')
    bytes  = $f.Length
    sha256 = (Get-FileHash $f.FullName -Algorithm SHA256).Hash.ToLower()
  }
}
$report = [pscustomobject]@{
  product  = "mario-contra"
  platform = "windows-x64"
  version  = $Version
  files    = $hashes
}
$report | ConvertTo-Json -Depth 5 | Set-Content dist/verification.json
Write-Host "pack complete: $($hashes.Count) files hashed"
