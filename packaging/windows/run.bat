@echo off
rem mario-contra launcher - starts the bundled NES emulator with the ROM.
rem %~dp0 always points at this file's folder, so the bundle stays portable
rem (USB stick, Program Files, anywhere).
setlocal
set "HERE=%~dp0"
if not exist "%HERE%emulator\fceux.exe" (
  echo [mario-contra] emulator\fceux.exe is missing - reinstall the package.
  exit /b 1
)
if not exist "%HERE%rom\mario-contra.nes" (
  echo [mario-contra] rom\mario-contra.nes is missing - reinstall the package.
  exit /b 1
)
start "" "%HERE%emulator\fceux.exe" --fullscreen 1 "%HERE%rom\mario-contra.nes"
endlocal
