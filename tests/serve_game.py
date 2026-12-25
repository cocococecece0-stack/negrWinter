from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from threading import Thread
from contextlib import contextmanager


@contextmanager
def game_page(data):
    class Document(BaseHTTPRequestHandler):
        def do_GET(self):
            self.send_response(200 if self.path == "/" else 204)
            self.send_header("Content-Type", "text/html; charset=utf-8")
            self.end_headers()
            if self.path == "/":
                self.wfile.write(data)

        def log_message(self, *args):
            pass

    with ThreadingHTTPServer(("127.0.0.1", 0), Document) as server:
        Thread(target=server.serve_forever, daemon=True).start()
        try:
            yield "http://127.0.0.1:%s/" % server.server_port
        finally:
            server.shutdown()
