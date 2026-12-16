#!/usr/bin/env python3
# minimal newc cpio writer + gzip (deterministic): mkcpio.py OUT.cpio.gz
import sys, gzip, io
files = [  # (name, mode, uid, gid, data)
    ('.', 0o040755, 0, 0, b''),
    ('init', 0o100750, 0, 0, b'#!/system/bin/sh\necho init\n' * 40),
    ('init.rc', 0o100750, 0, 2000, b'on boot\n    start foo\n' * 30),
    ('sbin', 0o040755, 0, 0, b''),
    ('sbin/adbd', 0o100755, 0, 0, bytes(range(256)) * 64),
    ('proc', 0o040555, 0, 0, b''),
    ('sys', 0o040555, 0, 0, b''),
    ('system', 0o040755, 0, 0, b''),
    ('default.prop', 0o100644, 0, 0, b'ro.secure=1\nro.debuggable=0\n'),
    ('lib', 0o040755, 0, 0, b''),
    ('lib/link', 0o120777, 0, 0, b'/system/lib/libc.so'),
    ('selinux_policy', 0o100644, 1000, 1000, b'x' * 1000),
]
out = io.BytesIO()
def hdr(ino, mode, uid, gid, nlink, size, namesize):
    return b'070701' + b''.join(b'%08X' % v for v in (ino, mode, uid, gid, nlink, 0x47F0F900, size, 0, 0, 0, 0, namesize, 0))
for i, (n, m, u, g, d) in enumerate(files, 1):
    nm = n.encode() + b'\0'
    out.write(hdr(i, m, u, g, 1, len(d), len(nm)) + nm)
    out.write(b'\0' * ((4 - (110 + len(nm)) % 4) % 4))
    out.write(d); out.write(b'\0' * ((4 - len(d) % 4) % 4))
nm = b'TRAILER!!!\0'
out.write(hdr(0, 0, 0, 0, 1, 0, len(nm)) + nm); out.write(b'\0' * ((4 - (110 + len(nm)) % 4) % 4))
raw = out.getvalue()
raw += b'\0' * ((512 - len(raw) % 512) % 512)
with open(sys.argv[1], 'wb') as f:
    f.write(gzip.compress(raw, 9, mtime=0))
