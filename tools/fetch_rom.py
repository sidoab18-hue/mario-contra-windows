#!/usr/bin/env python3
"""
fetch_rom.py - pull mario-contra.nes from the core repository
(sidoab18-hue/mario-contra) using GITHUB_TOKEN, inside the workflow only.

Order of preference:
  1. the latest successful release asset named mario-contra.nes
  2. the newest successful `build-rom` workflow artifact `mario-contra-rom`

The token is read from the environment and never printed; only the URL host
and the resulting sha256 are logged.
"""
import io
import json
import os
import sys
import urllib.request
import zipfile
import hashlib

API = 'https://api.github.com'
CORE = os.environ.get('CORE_REPO', 'sidoab18-hue/mario-contra')
TOKEN = os.environ.get('GITHUB_TOKEN') or os.environ.get('GH_TOKEN') or ''
OUT = os.environ.get('ROM_OUT', 'rom/mario-contra.nes')


def gh(path):
    req = urllib.request.Request(API + path)
    req.add_header('Accept', 'application/vnd.github+json')
    if TOKEN:
        req.add_header('Authorization', 'Bearer ' + TOKEN)
    with urllib.request.urlopen(req, timeout=120) as r:
        return r.read()


def download(url, accept='application/octet-stream'):
    # GitHub artifact archives: the API rejects 'application/zip' and
    # 'application/octet-stream' with HTTP 415, '*/*' is accepted (verified);
    # release assets take application/octet-stream. urllib follows the signed
    # blob redirect automatically.
    req = urllib.request.Request(url, headers={'User-Agent': 'mario-contra-ci'})
    req.add_header('Accept', accept)
    if TOKEN:
        req.add_header('Authorization', 'Bearer ' + TOKEN)
    with urllib.request.urlopen(req, timeout=300) as r:
        return r.read()


def from_release():
    rel = json.loads(gh(f'/repos/{CORE}/releases/latest'))
    for asset in rel.get('assets', []):
        if asset['name'].endswith('.nes'):
            data = download(asset['url'])
            return data, f"release {rel['tag_name']} asset {asset['name']}"
    raise RuntimeError('no .nes asset in the latest release')


def from_artifact():
    runs = json.loads(gh(f'/repos/{CORE}/actions/runs?per_page=30'))['workflow_runs']
    for run in runs:
        if run['name'] != 'build-rom':
            continue
        # accept completed successes and the run that is still finishing
        if run['conclusion'] not in ('success', None) or run['status'] not in ('completed', 'in_progress'):
            continue
        arts = json.loads(gh(f"/repos/{CORE}/actions/runs/{run['id']}/artifacts"))['artifacts']
        for a in arts:
            if a['name'] != 'mario-contra-rom' or a['expired']:
                continue
            blob = download(a['archive_download_url'], accept='*/*')
            z = zipfile.ZipFile(io.BytesIO(blob))
            for n in z.namelist():
                if n.endswith('.nes'):
                    return z.read(n), f"workflow run {run['id']} artifact {n}"
    raise RuntimeError('no successful build-rom artifact found')


def main():
    os.makedirs(os.path.dirname(OUT) or '.', exist_ok=True)
    for fn in (from_release, from_artifact):
        try:
            data, src = fn()
        except Exception as e:                        # noqa: BLE001
            print(f'{fn.__name__}: not available ({type(e).__name__}: {e})')
            continue
        open(OUT, 'wb').write(data)
        print(f'rom: {OUT} {len(data)} bytes sha256={hashlib.sha256(data).hexdigest()} from {src}')
        return 0
    print('FAILED: the core ROM could not be fetched from the core repository')
    return 1


if __name__ == '__main__':
    sys.exit(main())
