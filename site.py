"""A stand-in for sightora.si on this computer: only the addresses a new computer asks while it is set up. Made-up site, made-up keys."""
import json, os, re, sys, threading, time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
HERE = os.path.dirname(os.path.abspath(__file__)); OFFER = json.load(open(os.path.join(HERE, "offer.json")))
CAM = os.environ.get("CAM", "")                        # address of a camera, when there is one
codes = {"ABCD-2345": "new", "BCDE-3456": "new"}; keys, cuts, lock = {}, {}, threading.Lock()
codes = {k.replace("-", ""): v for k, v in codes.items()}
def note(*a):
    with lock, open(os.path.join(HERE, "site.log"), "a", encoding="utf-8") as f: f.write(time.strftime("%H:%M:%S ") + " ".join(str(x) for x in a) + "\n")
def mode():
    try: return open(os.path.join(HERE, "mode.txt")).read().strip()
    except OSError: return ""
class H(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"
    def log_message(self, *a): pass
    def out(self, code, body, kind="application/json", more=None):
        body = json.dumps(body, ensure_ascii=False).encode() if isinstance(body, (dict, list)) else body
        self.send_response(code); self.send_header("Content-Type", kind); self.send_header("Content-Length", str(len(body)))
        for k, v in (more or {}).items(): self.send_header(k, v)
        self.end_headers(); self.wfile.write(body)
    def do_GET(self):
        p = self.path.split("?")[0]; note("GET", p, self.headers.get("Range", ""))
        if p in ("/setup.ps1", "/setup.sh"): return self.out(200, open(os.path.join(HERE, p[1:]), "rb").read(), "text/plain; charset=utf-8")
        if p == "/api/setup":
            w = dict(OFFER["windows"])
            if mode() == "wrong": w.update(url="http://localhost:9180/wrong.sup", size=1000, sha256="0" * 64)
            if mode() == "cut": w.update(url="http://localhost:9180/cut.sup")
            return self.out(200, {"windows": w, "linux": OFFER["linux"]})
        if p == "/wrong.sup": return self.out(200, b"SIGHTORA-SUP-1\n{}\n" + b"x" * 1000, "application/octet-stream")
        if p == "/cut.sup":                              # the line breaks after 40 percent, once; then it goes on from there
            path = os.path.join(HERE, "whole.sup"); size = os.path.getsize(path); m = re.match(r"bytes=(\d+)-", self.headers.get("Range", "")); at = int(m[1]) if m else 0
            if at >= size: self.send_response(416); self.send_header("Content-Range", f"bytes */{size}"); self.send_header("Content-Length", "0"); return self.end_headers()
            stop = int(size * .4) if not cuts.get("done") else size; cuts["done"] = True
            self.send_response(206 if m else 200); self.send_header("Content-Length", str(size - at)); self.send_header("Accept-Ranges", "bytes")
            if m: self.send_header("Content-Range", f"bytes {at}-{size - 1}/{size}")
            self.end_headers(); note("cut.sup from", at, "to", stop)
            with open(path, "rb") as f:
                f.seek(at)
                while at < stop:
                    part = f.read(min(1 << 20, stop - at)); self.wfile.write(part); at += len(part)
            self.close_connection = True; return
        self.out(404, {"error": "no"})
    def do_POST(self):
        n = int(self.headers.get("Content-Length") or 0); b = json.loads(self.rfile.read(n) or b"{}"); p = self.path
        if p == "/api/edge/linux":
            c = re.sub(r"[\s-]", "", str(b.get("code"))).upper()
            if codes.get(c) != "new": note("linux: code refused"); return self.out(404, {"error": "This setup code does not work.", "code": "code_unknown"})
            note("linux: package handed out"); return self.out(200, open(os.path.join(HERE, "edge-linux.tgz"), "rb").read(), "application/gzip", {"X-Sightora-Version": OFFER["linux"]["version"], "X-Sightora-Sha256": OFFER["linux"]["sha256"]})
        if p == "/api/edge/claim":
            c = re.sub(r"[\s-]", "", str(b.get("code"))).upper(); was = codes.get(c); note("claim:", was or "unknown", "agent", self.headers.get("User-Agent"))
            if was != "new": return self.out(400, {"code": "used" if was else "unknown", "error": "This setup code does not work."})
            codes[c] = "used"; key = "sk_trial_" + os.urandom(16).hex(); keys[key] = c
            return self.out(200, {"key": key, "site": "Sınaq obyekti", "company": "Sınaq şirkəti", "computer": "Kompüter 1"})
        if self.headers.get("X-Site-Key") not in keys: note(p, "key refused"); return self.out(401, {"error": "Unknown key"})
        if p == "/api/edge/heartbeat":
            note("heartbeat:", json.dumps({k: b.get(k) for k in ("cameras", "host", "load") if b.get(k)}, ensure_ascii=False)[:900])
            cams = [{"id": "T-01", "name": "Sınaq kamerası", "zone": "Zal", "stream": {"type": "rtsp", "url": CAM}, "checks": [{"id": i, "event": i, "severity": "high"} for i in ("helmet", "vest", "fire", "crowd")]}] if CAM else []
            return self.out(200, {"site": {"id": "trial", "name": "Sınaq obyekti", "company": "Sınaq şirkəti", "computer": "Kompüter 1"}, "cameras": cams, "config_rev": 1, "next_sec": 10})
        note("POST", p); self.out(200, {"ok": True, "update": None})
ThreadingHTTPServer(("127.0.0.1", 9180), H).serve_forever()
