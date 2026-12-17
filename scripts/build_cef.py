#!/usr/bin/env python3
"""Build Dora's pinned CEF with proprietary codec support using the upstream builder.

The source/build workspace needs at least 200 GB free. Nothing is installed in
vendor/cef or published; select the resulting distribution with DORA_CEF_ROOT.
"""
import argparse
import hashlib
import json
import os
import pathlib
import platform
import shlex
import shutil
import subprocess
import sys
import urllib.request

ROOT = pathlib.Path(__file__).resolve().parents[1]


def configuration():
    return json.loads((ROOT / 'resources/cef.json').read_text())


def build_plan(workspace, config):
    return {
        'cefVersion': config['version'],
        'cefCommit': config['commit'],
        'minimumFreeBytes': config['codecBuild']['minimumFreeBytes'],
        'GN_DEFINES': config['codecBuild']['gnDefines'],
        'CEF_ARCHIVE_FORMAT': 'tar.bz2',
        'command': [sys.executable, str(workspace / 'automate-git.py'),
                    '--download-dir=' + str(workspace / 'chromium_git'),
                    '--branch=' + config['branch'], '--checkout=' + config['commit'],
                    '--arm64-build', '--no-debug-build', '--minimal-distrib-only',
                    '--no-chromium-history', '--with-pgo-profiles', '--build-log-file'],
    }


def available_bytes(workspace):
    location = workspace
    while not location.exists():
        location = location.parent
    return shutil.disk_usage(location).free


def preflight(workspace, config):
    if platform.system() != 'Darwin' or platform.machine() != 'arm64':
        raise ValueError('This recipe targets an Apple Silicon Mac.')
    if any(character.isspace() for character in str(workspace)):
        raise ValueError('Use a build workspace path without spaces for the upstream CEF tools.')
    free = available_bytes(workspace)
    minimum = config['codecBuild']['minimumFreeBytes']
    if free < minimum:
        raise ValueError(f'{workspace} has {free / 1e9:.1f} GB available; '
                         f'this engine build needs at least {minimum / 1e9:.0f} GB. '
                         'Choose a larger volume or free space before downloading Chromium.')
    subprocess.run(['xcrun', '--find', 'clang'], check=True, stdout=subprocess.DEVNULL)


def verified_script(config):
    url = f"https://raw.githubusercontent.com/chromiumembedded/cef/{config['commit']}/tools/automate/automate-git.py"
    with urllib.request.urlopen(url, timeout=60) as response:
        content = response.read(2 * 1024 * 1024)
    if hashlib.sha256(content).hexdigest() != config['automateSHA256']:
        raise ValueError('The upstream CEF build script did not match its pinned SHA-256.')
    return content


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--work-dir', required=True, type=pathlib.Path)
    parser.add_argument('--plan', action='store_true', help='Print the build command and available capacity without downloading or building')
    args = parser.parse_args()
    workspace = args.work_dir.expanduser().resolve()
    config = configuration()
    plan = build_plan(workspace, config)
    if args.plan:
        print(json.dumps(dict(plan, availableBytes=available_bytes(workspace)), indent=2))
        return
    preflight(workspace, config)
    content = verified_script(config)
    workspace.mkdir(parents=True, exist_ok=True)
    (workspace / 'automate-git.py').write_bytes(content)
    environment = dict(os.environ, GN_DEFINES=plan['GN_DEFINES'], CEF_ARCHIVE_FORMAT=plan['CEF_ARCHIVE_FORMAT'])
    subprocess.run(plan['command'], cwd=workspace, env=environment, check=True)
    distribution = workspace / 'chromium_git/chromium/src/cef/binary_distrib' / f"cef_binary_{config['version']}_macosarm64_minimal"
    if not (distribution / 'Release/Chromium Embedded Framework.framework').is_dir():
        raise ValueError(f'Build ended without the expected distribution: {distribution}')
    provenance = {key: plan[key] for key in ('cefVersion', 'cefCommit', 'GN_DEFINES')}
    provenance['automateSHA256'] = config['automateSHA256']
    (distribution / 'dora-codec-build.json').write_text(json.dumps(provenance, indent=2) + '\n')
    print('\nCodec-enabled engine built. Build Dora with:')
    print(f'DORA_CEF_ROOT={shlex.quote(str(distribution))} ./scripts/build.sh')
    print('Then run: python3 test/smoke.py --capabilities --require-h264')


if __name__ == '__main__':
    try:
        main()
    except (ValueError, OSError, subprocess.CalledProcessError) as error:
        raise SystemExit(str(error))
