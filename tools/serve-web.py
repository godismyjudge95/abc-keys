#!/usr/bin/env python3
"""Serves build/site on http://127.0.0.1:8767 with the same cross-origin isolation headers as a production server should send."""
import functools
import http.server
import pathlib

SITE = pathlib.Path(__file__).resolve().parent.parent / "build" / "site"


class Handler(http.server.SimpleHTTPRequestHandler):
    def end_headers(self):
        self.send_header("Cross-Origin-Opener-Policy", "same-origin")
        self.send_header("Cross-Origin-Embedder-Policy", "require-corp")
        super().end_headers()


http.server.ThreadingHTTPServer(("127.0.0.1", 8767), functools.partial(Handler, directory=SITE)).serve_forever()
