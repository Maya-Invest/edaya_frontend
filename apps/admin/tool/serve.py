"""Serve a web build locally, sending every page address to index.html."""

import http.server
import os
import sys


class Handler(http.server.SimpleHTTPRequestHandler):
    def send_head(self):
        path = self.translate_path(self.path)
        if not os.path.isfile(path):
            self.path = "/index.html"
        return super().send_head()

    def end_headers(self):
        self.send_header("Cache-Control", "no-store")
        super().end_headers()

    def log_message(self, *args):
        pass


root = sys.argv[1] if len(sys.argv) > 1 else "build/demo"
port = int(sys.argv[2]) if len(sys.argv) > 2 else 4180
os.chdir(root)
print(f"http://localhost:{port}")
http.server.ThreadingHTTPServer(("127.0.0.1", port), Handler).serve_forever()
