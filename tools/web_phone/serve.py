"""Serves the web version for HomeScreenTest and writes down what it reports.

    python3 serve.py FOLDER_OF_THE_BUILD

Pages send their state here every two seconds. The last one is in page.json,
all of them are in log.txt. While there is a file "closed", only that works.
"""

import http.server
import json
import pathlib
import sys
import threading
import time

BUILD = pathlib.Path(sys.argv[1])
OUT = pathlib.Path('/tmp/web_phone')
PREFIX = '/duel-companion/'
TYPES = {
    '.html': 'text/html', '.js': 'text/javascript', '.json': 'application/json',
    '.wasm': 'application/wasm', '.png': 'image/png', '.otf': 'font/otf',
}
REPORT = (pathlib.Path(__file__).parent / 'report.js').read_text()
PROBE = (pathlib.Path(__file__).parent / 'probe.html').read_bytes()
start = time.time()


class Handler(http.server.BaseHTTPRequestHandler):
    protocol_version = 'HTTP/1.1'

    def do_POST(self):
        body = self.rfile.read(int(self.headers['Content-Length'])).decode()
        with open(OUT / 'log.txt', 'a') as log:
            log.write(f'{time.time() - start:6.1f} {body}\n')
        if json.loads(body).get('kind') == 'page':
            (OUT / 'page.tmp').write_text(body)
            (OUT / 'page.tmp').rename(OUT / 'page.json')
        self.answer(b'', 'text/plain')

    def do_GET(self):
        path = self.path.split('?')[0]
        if path == '/probe.html':
            return self.answer(PROBE, 'text/html')
        if (OUT / 'closed').exists() or not path.startswith(PREFIX):
            return self.send_error(503)
        file = BUILD / (path[len(PREFIX):] or 'index.html')
        if not file.is_file():
            return self.send_error(404)
        body = file.read_bytes()
        if file.name == 'index.html':
            body = body.replace(b'<head>', f'<head><script>{REPORT}</script>'.encode(), 1)
        self.answer(body, TYPES.get(file.suffix, 'application/octet-stream'))

    def answer(self, body, kind):
        self.send_response(200)
        self.send_header('Content-Type', kind)
        self.send_header('Content-Length', str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, *args):
        pass


def serve(port):
    http.server.ThreadingHTTPServer(('127.0.0.1', port), Handler).serve_forever()


threading.Thread(target=serve, args=(8001,), daemon=True).start()
serve(8000)
