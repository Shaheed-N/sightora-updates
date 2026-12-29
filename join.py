"""python join.py old.exe parts new.exe : puts the new setup together and stops when one byte is different"""
import hashlib, json, struct, sys, zlib
a, d = open(sys.argv[1], 'rb').read(), open(sys.argv[2], 'rb').read()
n = struct.unpack('<I', d[:4])[0]; h = json.loads(d[4:4 + n]); x = zlib.decompress(d[4 + n:]); p, r = 0, []
if hashlib.sha256(a).hexdigest() != h['old']: sys.exit('other old file')
for o, l in h['ops']:
    if o < 0: r.append(x[p:p + l]); p += l
    else: r.append(a[o:o + l])
b = b''.join(r)
if hashlib.sha256(b).hexdigest() != h['new']: sys.exit('the new file is not the same')
open(sys.argv[3], 'wb').write(b); print('same as on the Mac:', h['new'])
