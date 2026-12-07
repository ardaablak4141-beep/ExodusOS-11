#!/usr/bin/env python3
"""Sanal makineyle dosya alışverişi (sadece 127.0.0.1; QEMU içinden http://10.0.2.2:8765).
GET /dosya   -> vm/share/dosya
PUT /ad      -> vm/inbox/ad olarak kaydeder"""
import http.server
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent / "vm"


class H(http.server.SimpleHTTPRequestHandler):
    def __init__(self, *a, **k):
        super().__init__(*a, directory=str(ROOT / "share"), **k)

    def do_PUT(self):
        name = Path(self.path).name or "upload.bin"
        n = int(self.headers.get("Content-Length", 0))
        (ROOT / "inbox" / name).write_bytes(self.rfile.read(n))
        self.send_response(200); self.end_headers(); self.wfile.write(b"ok")

    do_POST = do_PUT

    def log_message(self, *a):
        pass


http.server.ThreadingHTTPServer(("127.0.0.1", 8765), H).serve_forever()
