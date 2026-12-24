import json
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

PAGE = Path(__file__).with_name("index.html")
VERSION = "1.0"


class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path == "/":
            body = PAGE.read_bytes().replace(b"{{version}}", VERSION.encode())
            mime = "text/html"
        elif self.path == "/health":
            body = json.dumps({"status": "ok", "version": VERSION}).encode()
            mime = "application/json"
        else:
            self.send_error(404)
            return
        self.send_response(200)
        self.send_header("Content-Type", mime + "; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        self.wfile.write(body)


if __name__ == "__main__":
    host = "0.0.0.0" if Path("/.dockerenv").exists() else "127.0.0.1"
    ThreadingHTTPServer((host, 8765), Handler).serve_forever()
