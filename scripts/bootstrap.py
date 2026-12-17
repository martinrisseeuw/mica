#!/usr/bin/env python3
"""Download the pinned official CEF distribution and a project-local CMake."""
import hashlib
import json
import os
import pathlib
import subprocess
import sys
import tarfile
import urllib.parse
import urllib.request
import venv

ROOT = pathlib.Path(__file__).resolve().parents[1]


def configuration():
    return json.loads((ROOT / 'resources/cef.json').read_text())


def resolve_cef_root(environ=None):
    env = os.environ if environ is None else environ
    override = env.get('DORA_CEF_ROOT') or env.get('MICA_CEF_ROOT')
    if override:
        cef = pathlib.Path(override).expanduser().resolve()
        if not (cef / 'include/cef_version.h').is_file() or not (cef / 'Release/Chromium Embedded Framework.framework').is_dir():
            raise ValueError('DORA_CEF_ROOT must point to a complete CEF binary distribution.')
        return cef
    return ROOT / 'vendor/cef'


def main():
    config = configuration()
    name = config['archive']
    sha1 = config['archiveSHA1']
    # Upstream publishes SHA-1 checksums over HTTPS; this verifies the pinned archive.
    archive = ROOT / 'vendor' / name
    cef = resolve_cef_root()
    if not (cef / 'include/cef_version.h').exists():
        archive.parent.mkdir(parents=True, exist_ok=True)
        if not archive.exists():
            print('Downloading official CEF Apple Silicon distribution…', flush=True)
            urllib.request.urlretrieve('https://cef-builds.spotifycdn.com/' + urllib.parse.quote(name), archive)
        with archive.open('rb') as stream:
            actual = hashlib.file_digest(stream, 'sha1').hexdigest()
        if actual != sha1:
            raise SystemExit('CEF checksum mismatch; remove the downloaded archive and retry.')
        cef.mkdir(parents=True, exist_ok=True)
        with tarfile.open(archive) as tar:
            for member in tar.getmembers():
                parts = pathlib.PurePosixPath(member.name).parts
                if len(parts) < 2:
                    continue
                member.name = str(pathlib.PurePosixPath(*parts[1:]))
                tar.extract(member, cef, filter='data')
    python = ROOT / '.tools/python'
    if not (python / 'bin/cmake').exists():
        venv.create(python, with_pip=True)
        subprocess.run([str(python / 'bin/pip'), 'install', 'cmake==4.4.5'], check=True)
    subprocess.run([sys.executable, str(ROOT / 'scripts/bootstrap_sparkle.py')], check=True)
    subprocess.run([sys.executable, str(ROOT / 'scripts/bootstrap_import.py')], check=True)
    print('Dependencies ready.')


if __name__ == '__main__':
    try:
        main()
    except ValueError as error:
        raise SystemExit(str(error))
