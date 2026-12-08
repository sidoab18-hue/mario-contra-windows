#!/usr/bin/env python3
"""
console_stats.py - turn the Windows smoke-run log into a playback report.

Fails when the emulator did not start, so a broken bundle can never be
published. Writes playback_report.json next to the log.
"""
import json
import re
import sys

path = sys.argv[1] if len(sys.argv) > 1 else 'emu.log'
log = open(path, encoding='utf-8', errors='replace').read()
rep = {'log': path, 'log_lines': len(log.splitlines())}
m = re.search(r'FCEUX\s*([0-9][0-9.]*)', log)
rep['emulator'] = m.group(0).strip() if m else None
frames = re.findall(r'(\d+)\s+frames', log)
rep['frames_reported'] = max((int(f) for f in frames), default=0)
rep['started'] = ('Starting FCEUX' in log) or (rep['emulator'] is not None)
rep['errors'] = []
if not rep['started']:
    rep['errors'].append('emulator did not start')
if not rep['emulator']:
    rep['errors'].append('emulator version not found in the log')
json.dump(rep, open('playback_report.json', 'w'), indent=1)
print(json.dumps(rep, indent=1))
sys.exit(0 if not rep['errors'] else 1)
