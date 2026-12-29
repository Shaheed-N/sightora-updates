"""A pretend recorder: says yes to everything, sends nothing, writes down what it was asked."""
import socket, sys, threading
SDP = "v=0\r\no=- 1 1 IN IP4 127.0.0.1\r\ns=x\r\nt=0 0\r\nm=video 0 RTP/AVP 96\r\na=rtpmap:96 H264/90000\r\na=control:track1\r\n"
def one(c):
    f = c.makefile("rb")
    while (l := f.readline()):
        q = [l.decode().strip()]
        while (h := f.readline().decode().strip()): q.append(h)
        print(" | ".join(q), flush=True); m = q[0].split()[0]; b = SDP if m == "DESCRIBE" else ""
        x = "Session: 7\r\n" + ("Transport: RTP/AVP/TCP;unicast;interleaved=0-1\r\n" if m == "SETUP" else "") if m != "DESCRIBE" else "Content-Type: application/sdp\r\nContent-Length: %d\r\n" % len(b)
        try: c.sendall(("RTSP/1.0 200 OK\r\n%s\r\n%s\r\n%s" % (next(h for h in q if h.lower().startswith("cseq")), x, b)).encode())
        except OSError: return
s = socket.create_server(("127.0.0.1", int(sys.argv[1])))
while True: threading.Thread(target=one, args=(s.accept()[0],), daemon=True).start()
