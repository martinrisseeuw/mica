#!/usr/bin/env python3
"""Launch the real app against a localhost fixture using a disposable profile."""
import argparse, http.server, json, os, pathlib, subprocess, tempfile, threading, struct, zlib, shutil
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('--chrome-only', action='store_true', help='Run sidebar, address editor, appearance, and width restoration checks only')
parser.add_argument('--capabilities', action='store_true', help='Audit media codecs and web features in the actual Dora engine')
parser.add_argument('--require-h264', action='store_true', help='With --capabilities, fail unless H.264/AAC playback works')
options = parser.parse_args()
if options.require_h264 and not options.capabilities:
    parser.error('--require-h264 requires --capabilities')
if options.capabilities:
    options.chrome_only = True
suite = 'capabilities' if options.capabilities else ('chrome' if options.chrome_only else 'smoke')
ROOT = pathlib.Path(__file__).resolve().parents[1]
capabilities = []
def png_chunk(kind, data):
    return struct.pack('!I', len(data))+kind+data+struct.pack('!I', zlib.crc32(kind+data))
ICON = b'\x89PNG\r\n\x1a\n' + png_chunk(b'IHDR', struct.pack('!2I5B', 16,16,8,2,0,0,0)) + png_chunk(b'IDAT',zlib.compress((b'\0'+b'\x42\xb8\x83'*16)*16)) + png_chunk(b'IEND',b'')
class Handler(http.server.BaseHTTPRequestHandler):
    def do_POST(self):
        try:
            size = int(self.headers.get('Content-Length', '0'))
        except ValueError:
            self.send_error(400); return
        if not options.capabilities or self.path != '/capabilities-report' or not 0 < size < 65536:
            self.send_error(400); return
        capabilities.append(json.loads(self.rfile.read(size)))
        self.send_response(204); self.end_headers()
    def do_GET(self):
        if options.capabilities and self.path in ('/capabilities.js','/probe-worker.js','/media/h264-aac.mp4','/media/vp9-opus.webm'):
            if self.path == '/probe-worker.js':
                body = b'self.addEventListener("activate",event=>event.waitUntil(self.clients.claim()));'
                kind = 'application/javascript'
            else:
                body = (ROOT / 'test/fixtures' / self.path.lstrip('/')).read_bytes()
                kind = 'application/javascript' if self.path.endswith('.js') else ('video/mp4' if self.path.endswith('.mp4') else 'video/webm')
            self.send_response(200); self.send_header('Content-Type',kind); self.send_header('Content-Length',str(len(body))); self.end_headers(); self.wfile.write(body); return
        if self.path.startswith('/extension-package.crx'):
            body=b'Cr24'+b'\0'*12
            self.send_response(200);self.send_header('Content-Type','application/x-chrome-extension');self.send_header('Content-Disposition','attachment; filename="fixture.crx"');self.send_header('Content-Length',str(len(body)));self.end_headers();self.wfile.write(body);return
        if self.path.startswith('/favicon.png'):
            self.send_response(200); self.send_header('Content-Type','image/png'); self.send_header('Content-Length',str(len(ICON))); self.end_headers(); self.wfile.write(ICON); return
        if self.path.startswith('/disconnect'):
            self.connection.close()
            return
        title = 'Second page' if self.path.startswith('/second') else 'Searchlight fixture'
        if self.path.startswith('/set-cookie'):
            title = 'Cookie set'
        elif self.path.startswith('/check-cookie'):
            title = 'Cookie present' if 'space=development' in self.headers.get('Cookie', '') else 'Cookie absent'
        elif self.path.startswith('/set-incognito-cookie'):
            title = 'Incognito cookie set'
        elif self.path.startswith('/check-incognito-cookie'):
            title = 'Incognito cookie present' if 'incog=secret' in self.headers.get('Cookie', '') else 'Incognito cookie absent'
        elif self.path.startswith('/incognito-secret'):
            title = 'Incognito secret page'
        body = f'<!doctype html><title>{title}</title><link rel="icon" href="/favicon.png"><h1>{title}</h1><p>This fixture checks native Chromium browsing.</p><a href="/second">Next page</a><input placeholder="Type here">'.encode()
        if options.capabilities and self.path.startswith('/docs/'):
            body += b'<script src="/capabilities.js"></script>'
        if self.path.startswith('/shield'):
            body = f"""<!doctype html><title>Shield checking</title>
              <div class="ad-slot">Advertisement</div><div class="address">Useful content</div>
              <script>window.adResult='pending';</script>
              <script src="http://doubleclick.net:{self.server.server_port}/ad-script.js"
                onload="window.adResult='allowed'" onerror="window.adResult='blocked'"></script>
              <script>setInterval(()=>{{ document.title='Shield '+adResult+' '+
                (getComputedStyle(document.querySelector('.ad-slot')).display==='none'?'hidden':'visible')+' '+
                (getComputedStyle(document.querySelector('.address')).display!=='none'?'safe':'broken')+' '+
                (typeof __slSend==='undefined'?'isolated':'unsafe'); }},100);</script>""".encode()
        if self.path.startswith('/ad-script.js'):
            body = b'window.adScriptExecuted=true;'
        self.send_response(200)
        if self.path.startswith('/set-cookie'):
            self.send_header('Set-Cookie', 'space=development; Path=/; Max-Age=3600; SameSite=Lax')
        elif self.path.startswith('/set-incognito-cookie'):
            self.send_header('Set-Cookie', 'incog=secret; Path=/; Max-Age=3600; SameSite=Lax')
        self.send_header('Content-Type', 'application/javascript' if self.path.startswith('/ad-script.js') else 'text/html; charset=utf-8')
        self.send_header('Content-Length', str(len(body)))
        self.end_headers()
        self.wfile.write(body)
    def log_message(self, *_): pass
server = http.server.ThreadingHTTPServer(('127.0.0.1', 0), Handler)
threading.Thread(target=server.serve_forever, daemon=True).start()
with tempfile.TemporaryDirectory(prefix='searchlight-smoke-') as directory:
    root = pathlib.Path(directory)
    result = root / 'result.json'
    env = dict(os.environ, SEARCHLIGHT_PROFILE=str(root / 'profile'), SEARCHLIGHT_TEST_MODE='1',
               SEARCHLIGHT_SMOKE_URL=f'http://127.0.0.1:{server.server_port}/',
               SEARCHLIGHT_SMOKE_RESULT=str(result))
    artifact = ROOT / 'artifacts'
    artifact.mkdir(exist_ok=True)
    env['SEARCHLIGHT_SMOKE_SCREENSHOT'] = str(artifact / 'native-start-page.png')
    env.pop('MICA_PROFILE', None)  # The test must never inherit a real profile override.
    env['SEARCHLIGHT_SMOKE_CHROME_ONLY'] = '1' if options.chrome_only else '0'
    results = []
    for phase in (['initial'] if options.capabilities else ['initial', 'restore']):
        result.unlink(missing_ok=True)
        if phase == 'restore':
            env['SEARCHLIGHT_SMOKE_RESTORE'] = '1'
        with (artifact / f'{suite}-{phase}.log').open('w') as log:
            app = subprocess.Popen([str(ROOT / 'dist/Dora.app/Contents/MacOS/Dora')], env=env, stdout=log, stderr=log)
            try:
                code = app.wait(timeout=75)
            except subprocess.TimeoutExpired:
                app.terminate()
                try: app.wait(timeout=5)
                except subprocess.TimeoutExpired: app.kill(); app.wait()
                shutil.copy2(root / 'profile/chromium.log', artifact / f'{suite}-{phase}-chromium.log')
                raise SystemExit(f'Smoke test timed out; see artifacts/{suite}-{phase}.log')
        if not result.exists():
            raise SystemExit(f'App exited {code} without a smoke result; see artifacts/{suite}-{phase}.log')
        payload = json.loads(result.read_text())
        payload['exitCode'] = code
        payload['phase'] = phase
        results.append(payload)
        (artifact / f'{suite}-result.json').write_text(json.dumps(results, indent=2))
        print(json.dumps(payload, indent=2), flush=True)
        if not payload['passed'] or code:
            raise SystemExit(1)
server.shutdown()
if options.capabilities:
    report = capabilities[-1] if capabilities else {'probeError':'The browser did not return a capability report'}
    failures = []
    if report.get('probeError'):
        failures.append(report['probeError'])
    else:
        if report['playback']['vp9_opus']['state'] != 'playing':
            failures.append('The VP9/Opus playback control failed')
        if options.require_h264 and (
            not report['codecs']['h264']
            or not report['codecs']['aac']
            or not report['mediaSource']['h264']
            or not report['mediaSource']['aac']
            or report['playback']['h264_aac']['state'] != 'playing'
        ):
            failures.append('H.264/AAC playback is unavailable in this engine')
    report['requiredH264'] = options.require_h264
    report['failures'] = failures
    (artifact / 'web-capabilities.json').write_text(json.dumps(report, indent=2) + '\n')
    print(json.dumps(report, indent=2))
    if failures:
        raise SystemExit('; '.join(failures) + '; see artifacts/web-capabilities.json')
