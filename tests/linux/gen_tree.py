#!/usr/bin/env python3
"""Creates a reproducible Android-like partition tree for round-trip tests.

usage: gen_tree.py OUTDIR NAME [SEED]
  OUTDIR/NAME/...            the tree (root of the partition; for "system" the layout is system/system/...)
  OUTDIR/NAME.file_contexts  SELinux labels (regex path context)
  OUTDIR/NAME.fs_config      path uid gid mode [capabilities=...]
All mtimes are fixed (2009-01-01), content comes from a seeded PRNG, so the same call always gives the same bytes.
"""
import os, random, stat, sys

out, name = sys.argv[1], sys.argv[2]
seed = int(sys.argv[3]) if len(sys.argv) > 3 else 1
rnd = random.Random(seed)
MTIME = 1230768000  # 2009-01-01
root = os.path.join(out, name)
os.makedirs(root, exist_ok=True)

entries = []  # (path relative to partition root, uid, gid, mode, context, caps)

def blob(n):
    return rnd.randbytes(n)

def mkdir(rel, mode=0o755, uid=0, gid=0, ctx="u:object_r:system_file:s0"):
    p = os.path.join(root, rel)
    os.makedirs(p, exist_ok=True)
    os.chmod(p, mode)
    entries.append((rel, uid, gid, mode, ctx, None))

def mkfile(rel, data, mode=0o644, uid=0, gid=0, ctx="u:object_r:system_file:s0", caps=None):
    p = os.path.join(root, rel)
    os.makedirs(os.path.dirname(p), exist_ok=True)
    with open(p, "wb") as f:
        f.write(data)
    os.chmod(p, mode)
    entries.append((rel, uid, gid, mode, ctx, caps))

def symlink(rel, target, ctx="u:object_r:system_file:s0"):
    p = os.path.join(root, rel)
    os.makedirs(os.path.dirname(p), exist_ok=True)
    if os.path.lexists(p):
        os.remove(p)
    os.symlink(target, p)
    entries.append((rel, 0, 0, 0o777, ctx, None))

top = name  # partition name = top directory, like in a firmware image
sysdir = "system" if name == "system" else name

mkdir(".")  # the partition root itself
mkdir("bin", 0o755, 0, 2000)
mkdir("etc", 0o755)
mkdir("etc/permissions", 0o755)
mkdir("lib64", 0o755)
mkdir("app", 0o755)
mkdir("app/Foo", 0o755)
mkdir("priv-app", 0o755)
mkdir("empty_dir", 0o750)
mkdir("lost+found", 0o700) if False else None

mkfile("build.prop", b"ro.build.id=TEST.%d\nro.product.name=uka_test\nro.build.version.sdk=34\n" % seed, 0o600)
mkfile("bin/toybox", blob(300_000), 0o755, 0, 2000, "u:object_r:system_file:s0")
mkfile("bin/sh", blob(1234), 0o755, 0, 2000)
mkfile("bin/ping", blob(4000), 0o755, 0, 2000, "u:object_r:system_file:s0", "0x2000")  # CAP_NET_RAW(13) = 0x2000
mkfile("etc/hosts", b"127.0.0.1 localhost\n", 0o644)
mkfile("etc/permissions/a.xml", b"<permissions/>\n" * 50, 0o644)
mkfile("etc/permissions/b.xml", b"<p/>" * 5000, 0o644)
mkfile("lib64/libfoo.so", blob(2_500_000), 0o644)           # > 2 MB: several extents
mkfile("lib64/libbar.so", blob(70_000), 0o644)
mkfile("app/Foo/Foo.apk", blob(1_200_000), 0o644, 0, 0, "u:object_r:system_app_file:s0")
mkfile("priv-app/zero.bin", b"\0" * 262144, 0o644)           # compressible
mkfile("etc/empty.txt", b"", 0o644)                           # empty file
mkfile("etc/odd-name_1.2.conf", b"x\n", 0o640, 1000, 1000)    # other owner
mkfile("etc/setuid-test", blob(100), 0o4755, 0, 0)            # setuid bit
if not os.environ.get("NOUNI"):
    mkfile("etc/uni-éü.txt", b"unicode\n", 0o644)       # non-ASCII name
# sparse file with a hole
sp = os.path.join(root, "app", "holey.bin")
with open(sp, "wb") as f:
    f.write(b"A" * 4096)
    f.seek(8 * 1024 * 1024)
    f.write(b"B" * 4096)
os.chmod(sp, 0o644)
entries.append(("app/holey.bin", 0, 0, 0o644, "u:object_r:system_file:s0", None))
# symlinks
symlink("bin/ls", "toybox")
symlink("bin/cat", "toybox")
symlink("etc/link-abs", "/system/etc/hosts")
symlink("lib", "lib64")
symlink("etc/dangling", "nonexistent-target")
# hard link
if not os.environ.get("NOHL"):
    os.link(os.path.join(root, "etc/hosts"), os.path.join(root, "etc/hosts.hardlink"))
    entries.append(("etc/hosts.hardlink", 0, 0, 0o644, "u:object_r:system_file:s0", None))

# fixed mtimes everywhere (symlinks too)
for dp, dn, fn in os.walk(root, topdown=False):
    for n in fn + dn:
        os.utime(os.path.join(dp, n), (MTIME, MTIME), follow_symlinks=False)
os.utime(root, (MTIME, MTIME))

# metadata: paths inside the image use the partition name as first component ("system/bin/sh")
with open(os.path.join(out, name + ".file_contexts"), "w", encoding="utf-8") as fc, \
     open(os.path.join(out, name + ".fs_config"), "w", encoding="utf-8") as fs:
    for rel, uid, gid, mode, ctx, caps in sorted(entries):
        path = name if rel == "." else name + "/" + rel
        esc = path.replace(".", "\\.").replace("+", "\\+")
        if rel == ".":
            fc.write(f"/{esc}(/.*)? {ctx}\n")      # root: make_ext4fs looks up "/system/"
        else:
            fc.write(f"/{esc} {ctx}\n")
        line = f"{path} {uid} {gid} {mode & 0o7777:o}"
        if caps:
            line += f" capabilities={caps}"
        fs.write(line + "\n")
    fc.write(f"/{name}/lost\\+found u:object_r:system_file:s0\n")
print(f"tree {root}: {len(entries)} entries")
