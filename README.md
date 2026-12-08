# mario-contra-windows

Windows packaging for the **mario-contra** NES core (`sidoab18-hue/mario-contra`).

The ROM is not rebuilt here with a different toolchain: this repo *consumes* the
ROM built by the core repo, verifies its contract, plays it back with a real NES
emulator on Windows, and wraps it in Windows-native bundles. Everything runs in
GitHub Actions on `windows-latest` — nothing is built on a user machine.

## Artefacts

| artefact | content |
|---|---|
| `dist/mario-contra-<ver>-win64.zip` | portable tree: `run.bat` + `rom/` + `emulator/` + `docs/` |
| `dist/mario-contra-<ver>-setup.exe` | Inno Setup installer, compiled on the runner |
| `dist/portable/` | the same tree, unpacked (no installer needed) |
| `dist/verification.json` | ROM contract + sha256 of every packaged file |

## Layout

```
packaging/windows/run.bat          launcher (portable, %~dp0 based)
packaging/windows/installer.iss    Inno Setup definition
packaging/windows/manifest.json    bundle descriptor
tools/windows/pack.ps1             builds every artefact on the runner
tools/windows/verify_rom.py        ROM contract gate (size/PRG/CHR/mapper)
tools/windows/console_stats.py     playback report from the smoke-run log
tools/fetch_rom.py                 downloads the ROM from the core repo release/workflow
```

## CI

`.github/workflows/windows-build.yml` (windows-latest):
checkout → fetch the ROM → verify contract → pack → smoke-run the emulator for
a fixed number of frames → publish artefacts. A failed ROM check or a missing
emulator fails the build, so a broken bundle can never be published.
