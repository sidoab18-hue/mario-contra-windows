#!/usr/bin/env python3
"""console_stats.py - turn the Windows smoke run into a playback report.

The packaged FCEUX build is a GUI binary whose stdout is unreliable, so the
Lua smoke script writes a report file. The log is used only as a secondary
source of information. The script fails when neither source proves playback.
"""
import json
import os
import re
import sys

log_path = sys.argv[1] if len(sys.argv) > 1 else 'emu.log'
report_path = sys.argv[2] if len(sys.argv) > 2 else 'smoke_report.txt'

rep = {'log': log_path, 'report': report_path, 'started': False,
       'frames_reported': 0, 'errors': []}

log = ''
for candidate in (log_path, 'emu.err'):
    if os.path.exists(candidate):
        log += open(candidate, encoding='utf-8', errors='replace').read()
rep['log_lines'] = len(log.splitlines())
m = re.search(r'FCEUX\s*([0-9][0-9.]*)', log)
rep['emulator'] = m.group(0).strip() if m else None
if 'Starting FCEUX' in log:
    rep['started'] = True

if os.path.exists(report_path):
    kv = {}
    for line in open(report_path, encoding='utf-8', errors='replace'):
        if '=' in line:
            k, v = line.strip().split('=', 1)
            kv[k] = v
    rep['smoke'] = kv
    rep['frames_reported'] = int(kv.get('frames', 0) or 0)
    if kv.get('ok') == 'true':
        rep['started'] = True
    else:
        rep['errors'].append('smoke report did not confirm playback')
else:
    rep['errors'].append('the Lua smoke report was not written')

# the desktop capture is decisive: if the game's own palette colours are on
# screen, the packaged ROM is definitely running in the packaged emulator
for proof_path in ('window_proof.json', 'screen_proof.json'):
    if not os.path.exists(proof_path):
        continue
    try:
        proof = json.load(open(proof_path))
        rep['screen_proof'] = proof
        rep['proof_source'] = proof_path
        if proof.get('ok'):
            rep['started'] = True
            rep['errors'] = [e for e in rep['errors']
                             if 'Lua' not in e and 'did not start' not in e
                             and 'not found in the log' not in e]
    except Exception as exc:                       # noqa: BLE001
        rep['errors'].append(f'{proof_path} unreadable: {exc}')

if not rep['started']:
    rep['errors'].append('emulator did not start')
# the smoke report is the authoritative proof: a Qt GUI build can run the ROM
# perfectly while writing nothing to a redirected stdout
if not rep['emulator'] and not rep.get('smoke'):
    rep['errors'].append('emulator version not found in the log, and no Lua report')

json.dump(rep, open('playback_report.json', 'w'), indent=1)
print(json.dumps(rep, indent=1))
sys.exit(0 if not rep['errors'] else 1)
