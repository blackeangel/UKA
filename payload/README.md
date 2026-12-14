# payload/

`pyroot.tar.xz` is the python 3.11 runtime for the python helpers of UKA
(`bin_system/*.py`, `ubifs_unpack.py`, `OppoDecrypt-main`, ...). The installer unpacks it
into `binary/pyroot/`; the wrapper `binary/python31` starts it with `UKA_PY` pointing there.
It is a tar.xz (not loose files) because it holds 8 200 small files and 376 symlinks.

| | |
|---|---|
| size | 28409560 bytes |
| sha256 | `2a3f495f535f82e5c33259dc9c4ff48c491b1ec66a4dfee1b83a7a0f0426e9fe` |
| unpacked | ~180 MB (the 5.39 tree was ~228 MB) |
| contents | `usr/bin`, `usr/lib` (python 3.11, ubi_reader, pycryptodome(x), zstandard, protobuf, ...) |

## Where it comes from

The `python31_64.tar.xz` that shipped with UKA 5.39 (arm64 python 3.11), processed by
`tools/make-pyroot.sh`. The script changes exactly this:

* 11 symlinks pointed at `/data/local/python31/...` (for example `libz.so -> /data/local/python31/usr/lib/libz.so.1.2.13`).
  They are now relative (`libz.so -> libz.so.1.2.13`), so the tree works in any folder.
* Build-time leftovers that nothing can use at run time are removed: `usr/include`,
  `*.a` and `*.la`, `usr/lib/pkgconfig`, `python3.11/config-3.11` (a 33 MB `libpython3.11.a`),
  the lldb debugger (`liblldb.so`, `lldb-argdumper`, the `lldb` python package),
  the pip/setuptools bootstrap wheels, `get-pip.py` and the old python `sdat2img.py`.
* Folder modes are 755, files 755 (were executable) or 644, owner root.
* File times are kept: the shipped `__pycache__/*.pyc` are valid only for the original
  `.py` times.

Checked with `readelf -d` on all 186 ELF files: no library need is unresolved that was
resolved before. (9 needs were already unresolved in 5.39 and still are: `libreadline`,
`libncursesw`, `libtk/libtcl`, `libxml2`, `libgdbm_compat`, `libpanelw`, `libexpat`,
`libandroid-posix-semaphore`; `libexpat` comes from Android itself. The modules that need
them (`readline`, `curses`, `_tkinter`, ...) did not import on a clean device before either.)

## Rebuilding

```sh
tools/make-pyroot.sh python31_64.tar.xz payload/pyroot.tar.xz
```

## A lighter payload (not done)

`docs/DEPENDENCIES.md`, section 6, says what the python programs of UKA import and what nothing
imports. By that scan about 79 MB of the ~180 MB could go: packages nothing imports (`pip`,
`zstandard`, protobuf, `requests`, `bs4`, ...; about 34 MB), build tools (`Cython`, `setuptools`,
`pkg_resources`, `wheel`, `cffi`, `pycparser`; about 24 MB), the busybox, openssl and console
scripts in `usr/bin` (about 8 MB) and the parts of the standard library a phone cannot use
(`idlelib`, `tkinter`, `turtledemo`, `lib2to3`, `ensurepip`; about 13 MB).

It is not done: the scan sees `import` statements only, and a smaller payload could not be tested
on a phone here. These must stay: `usr/bin/7z` (run by `bin_system/main.py`), `usr/bin/python3.11`,
`usr/bin/ubireader_*` and every package that the programs import, `dependency_injector`
(OppoDecrypt) among them.
