#!/usr/bin/env python3
"""treesig.py DIR [--mtime] [--owner] : canonical listing of a tree for comparisons."""
import hashlib, os, stat, sys
root = sys.argv[1]
want_m = "--mtime" in sys.argv
want_o = "--owner" in sys.argv
rows = []
for dp, dn, fn in os.walk(root):
    for n in sorted(dn + fn):
        p = os.path.join(dp, n)
        rel = os.path.relpath(p, root)
        st = os.lstat(p)
        t = stat.S_IFMT(st.st_mode)
        extra = f" mode={st.st_mode & 0o7777:o}"
        if want_o:
            extra += f" own={st.st_uid}:{st.st_gid}"
        if want_m:
            extra += f" mtime={int(st.st_mtime)}"
        if t == stat.S_IFLNK:
            rows.append(f"L {rel} -> {os.readlink(p)}" + (extra if want_o or want_m else ""))
        elif t == stat.S_IFDIR:
            rows.append(f"D {rel}{extra}")
        elif t == stat.S_IFREG:
            h = hashlib.sha256()
            with open(p, "rb") as f:
                for b in iter(lambda: f.read(1 << 20), b""):
                    h.update(b)
            rows.append(f"F {rel} size={st.st_size} nlink={st.st_nlink} sha={h.hexdigest()[:16]}{extra}")
        else:
            rows.append(f"? {rel} type={t:o}")
print("\n".join(sorted(rows)))
