#!/usr/bin/env python3
"""Check Find through native key events in an isolated Dora profile."""
import argparse
import http.server
import json
import os
import pathlib
import subprocess
import tempfile
import threading

ROOT = pathlib.Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('--app', type=pathlib.Path, default=ROOT / 'dist/Dora.app')
options = parser.parse_args()


class Handler(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path == '/scroll':
            body = (
                b'<!doctype html><title>Find scroll fixture</title>'
                b'<style>'
                b'html{scroll-behavior:smooth}'
                b'body{margin:0;width:3600px;height:6200px;position:relative;font:16px/1.4 sans-serif}'
                b'#pane{position:absolute;top:40px;left:40px;width:320px;height:180px;overflow:auto;border:1px solid #999}'
                b'#pane-inner{height:1600px;position:relative}'
                b'#pane-hit{position:absolute;top:980px;left:12px;margin:0}'
                b'#pane-split{position:absolute;top:1280px;left:12px;margin:0}'
                b'#frame{position:absolute;top:40px;left:400px;width:280px;height:180px;border:8px solid #999;padding:4px}'
                b'#near{position:absolute;top:250px;left:40px;margin:0}'
                b'#mid{position:absolute;top:2200px;left:40px;margin:0}'
                b'#far{position:absolute;top:4800px;left:40px;margin:0}'
                b'#wide{position:absolute;top:2200px;left:2600px;margin:0;white-space:nowrap}'
                b'#zoomhit{position:absolute;top:3600px;left:40px;margin:0}'
                b'</style>'
                b'<div id="pane"><div id="pane-inner">'
                b'<p id="pane-hit">paneneedle</p>'
                b'<p id="pane-split"><b>split</b>needle</p>'
                b'</div></div>'
                b'<iframe id="frame" src="/frame"></iframe>'
                b'<p id="near">visibleanchor</p>'
                b'<p id="mid">farneedle</p>'
                b'<p id="far">farneedle</p>'
                b'<p id="wide">wideneedle</p>'
                b'<p id="zoomhit">zoomneedle</p>'
            )
        elif self.path == '/frame':
            body = (
                b'<!doctype html><style>body{margin:0;height:1400px;position:relative;font:16px/1.4 sans-serif}'
                b'#inner{position:absolute;top:900px;left:12px;margin:0}</style>'
                b'<p id="inner">frameneedle</p>'
            )
        else:
            body = b'<!doctype html><title>Find fixture</title><p>m</p><p>m</p><p>m</p><input placeholder="Type here">'
        self.send_response(200)
        self.send_header('Content-Type', 'text/html; charset=utf-8')
        self.send_header('Content-Length', str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, *_):
        pass


server = http.server.ThreadingHTTPServer(('127.0.0.1', 0), Handler)
threading.Thread(target=server.serve_forever, daemon=True).start()
artifact = ROOT / 'artifacts'
artifact.mkdir(exist_ok=True)
try:
    with tempfile.TemporaryDirectory(prefix='searchlight-smoke-find-') as directory:
        root = pathlib.Path(directory)
        result = root / 'result.json'
        env = {key: value for key, value in os.environ.items()
               if not key.startswith(('MICA_', 'SEARCHLIGHT_'))}
        env.update(SEARCHLIGHT_PROFILE=str(root / 'profile'), SEARCHLIGHT_TEST_MODE='1',
                   SEARCHLIGHT_SMOKE_URL=f'http://127.0.0.1:{server.server_port}/',
                   SEARCHLIGHT_SMOKE_RESULT=str(result), MICA_FIND_PROBE='1')
        with (artifact / 'find-smoke.log').open('w') as log:
            app = subprocess.Popen([str(options.app / 'Contents/MacOS/Dora')],
                                   env=env, stdout=log, stderr=log)
            try:
                code = app.wait(timeout=65)
            except subprocess.TimeoutExpired:
                app.terminate()
                try:
                    app.wait(timeout=5)
                except subprocess.TimeoutExpired:
                    app.kill()
                    app.wait()
                raise SystemExit('Find test timed out; see artifacts/find-smoke.log')
        if not result.exists():
            raise SystemExit(f'App exited {code} without a result; see artifacts/find-smoke.log')
        payload = json.loads(result.read_text())
        payload['exitCode'] = code
        (artifact / 'find-smoke.json').write_text(json.dumps(payload, indent=2) + '\n')
        print(json.dumps(payload, indent=2))
        if code or not payload['passed']:
            raise SystemExit(1)
finally:
    server.shutdown()
    server.server_close()
