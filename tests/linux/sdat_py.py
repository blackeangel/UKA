#!/usr/bin/env python3
"""Independent reference implementation of the Android block-OTA 'new.dat + transfer.list' format
(only new/zero/erase commands, which is all a full-image img2sdat produces).
  sdat_py.py encode RAW.img OUTDIR NAME [VER]   -> OUTDIR/NAME.new.dat, NAME.transfer.list, NAME.patch.dat
  sdat_py.py decode NAME.transfer.list NAME.new.dat OUT.img
  sdat_py.py info NAME.transfer.list
"""
import sys, os
BS = 4096

def rng(s):
    a = [int(x) for x in s.split(',')]
    assert a[0] == len(a) - 1 and a[0] % 2 == 0, s
    return [(a[i], a[i + 1]) for i in range(1, len(a), 2)]

def parse(tl):
    lines = open(tl).read().split('\n')
    ver = int(lines[0]); total = int(lines[1])
    i = 4 if ver >= 2 else 2
    cmds = []
    for l in lines[i:]:
        if not l.strip():
            continue
        c, _, rest = l.partition(' ')
        cmds.append((c, rng(rest.split(' ')[-1]) if c in ('new', 'zero', 'erase') else None, l))
    return ver, total, cmds

def decode(tl, dat, out):
    ver, total, cmds = parse(tl)
    f = open(dat, 'rb'); o = open(out, 'wb')
    end = 0
    for c, rs, l in cmds:
        if c == 'new':
            for a, b in rs:
                o.seek(a * BS); n = (b - a) * BS
                data = f.read(n)
                assert len(data) == n, 'new.dat too short'
                o.write(data); end = max(end, b)
        elif c in ('zero', 'erase'):
            for a, b in rs:
                end = max(end, b)
        else:
            raise SystemExit('unsupported command: ' + l)
    o.truncate(end * BS)
    assert f.read(1) == b'', 'new.dat has trailing data'
    return total, end

def encode(img, outdir, name, ver=4):
    os.makedirs(outdir, exist_ok=True)
    size = os.path.getsize(img); assert size % BS == 0
    nb = size // BS
    runs = []  # (kind, start, end)
    zero = bytes(BS)
    with open(img, 'rb') as f, open(os.path.join(outdir, name + '.new.dat'), 'wb') as d:
        cur = None
        for b in range(nb):
            blk = f.read(BS)
            k = 'zero' if blk == zero else 'new'
            if k == 'new':
                d.write(blk)
            if cur and cur[0] == k and (k == 'zero' or cur[2] - cur[1] < 1024):
                cur[2] = b + 1
            else:
                if cur: runs.append(tuple(cur))
                cur = [k, b, b + 1]
        if cur: runs.append(tuple(cur))
    lines = [str(ver), str(nb)]
    if ver >= 2: lines += ['0', '0']
    for k, a, b in runs:
        lines.append('%s 2,%d,%d' % (k, a, b))
    open(os.path.join(outdir, name + '.transfer.list'), 'w').write('\n'.join(lines) + '\n')
    open(os.path.join(outdir, name + '.patch.dat'), 'wb').close()

if __name__ == '__main__':
    a = sys.argv[1:]
    if a[0] == 'encode': encode(a[1], a[2], a[3], int(a[4]) if len(a) > 4 else 4)
    elif a[0] == 'decode': print('decoded: total blocks %d, image blocks %d' % decode(a[1], a[2], a[3]))
    elif a[0] == 'info':
        v, t, c = parse(a[1]); print('version', v, 'blocks', t, 'cmds', len(c), sorted(set(x[0] for x in c)))
