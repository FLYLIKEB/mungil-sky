# python3 tools/serve_nostore.py <dir> [port]  — http.server with Cache-Control: no-store, 127.0.0.1 only.
import functools, http.server, sys
class H(http.server.SimpleHTTPRequestHandler):
    def end_headers(self):
        self.send_header("Cache-Control", "no-store")
        super().end_headers()
d, port = sys.argv[1], int(sys.argv[2]) if len(sys.argv) > 2 else 50901
http.server.ThreadingHTTPServer(("127.0.0.1", port), functools.partial(H, directory=d)).serve_forever()
