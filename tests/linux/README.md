# tests/linux - the real menu on a PC

The shell scripts of UKA run on a PC too, if the tools they call are x86_64 builds: the same
`binary/menu`, `menu.d/*.sh`, `unpack_img`, `pack_img*`, `pack_super_img`, ... without any change.
Then a flow can be run end to end (unpack an image, build it again) and the result can be looked at
with tools that are not UKA's. This folder has what is needed for that. It is test support, it is not
part of the module (`tools/build-zip.sh` does not pack it).

## What is here

| File | What it is |
|---|---|
| `env.sh` | source it (bash). `lx_sync` mirrors `binary/` into a scratch folder and puts the x86_64 tools over the aarch64 ELF files of the repository; `lx_fresh`, `lx_menu` run the menu with answers from a string; `lx_chk_ext4` and `lx_chk_erofs` check an image with e2fsck + debugfs, dump.erofs + extract.erofs |
| `ext4-roundtrip.sh` | tree -> make_ext4fs -> menu unpack -> menu build (sparse, raw, e2fsdroid) -> the tree in the new image must be the one that went in; and a non-ASCII file name, which e2fsdroid refuses: the build has to fail cleanly and leave no `system.new.img` |
| `erofs-roundtrip.sh` | tree -> mkfs.erofs (lz4hc, not compressed) -> menu unpack -> erofs to erofs must give the image that went in, byte for byte; erofs to ext4; ext4 to erofs; the setuid bit must survive |
| `partition-search.sh` | menu 3 "Search for partitions" (`becap` in `binary/mmm`) on a fake `/dev/block` and `/sys/class/block` in a chroot: the list from `bin_utils block_finder`, the shell loops it falls back to, both must give the same names and sizes; the aarch64 `binary/bin_utils` of the module is run too if qemu-user is installed. Needs root; exit 77 when it cannot run |
| `perm-fs-wrapper.sh` | `binary/perm_fs` (the "checking fs_config" step of the pack scripts) under mksh, bash and dash: `bin_utils perm_fs` does the work, an old `bin_utils` (answers "Wrong function name is specified!") sends it to `perm-fs.android`, the probe runs once per session, `config_e2fs=1` picks the e2fsdroid config, a failing tool makes the wrapper return 1; with the real tools the fs_config, log and cache are the expected ones. No root needed |
| `sdat-wrapper.sh` | the `.dat` / `.br` helpers of `binary/menu.d/34_sdat.sh` and `binary/konvert_dat_br` under mksh, bash and dash: `bin_utils sdat-tools` and `bin_utils brotli` do the work, an old `bin_utils` sends it to `sdat-tools` and `brotli`, the probe runs once per session, a failing tool leaves no half-written image; with the real tools images go to `.new.dat[.br]` and back unchanged and both ways write the same files. No root needed |
| `gen_tree.py` | a reproducible Android-like partition tree (setuid, capabilities, symlinks incl. dangling, hard link, empty file, 8 MiB sparse file, non-ASCII name; `NOUNI=1`, `NOHL=1` leave the last two out) with `file_contexts` and `fs_config` |
| `treesig.py` | one line per file / directory / link of a tree (type, path, size, sha256, mode, link target): two trees are the same if the lists are the same |
| `sdat_py.py` | an independent encoder and decoder of `new.dat` + `transfer.list` (v1-v4; new, zero, erase), to check what sdat-tools and menu 5 / 8 produce without using them |
| `mkcpio.py` | a deterministic newc cpio.gz writer (there was no `cpio` to make a ramdisk with) |
| `unf2fs.shim` | **a test double**, not the real unf2fs: runs `f2fs_extract` of blackeangel/f2fs_unpacker and writes `fs_config` / contexts in the shape `unpack_img_f2fs` expects. The source of the real unf2fs was not found |

## Run

```sh
sudo mkdir -p /system/bin && sudo ln -sf "$(command -v mksh)" /system/bin/sh   # #!/system/bin/sh; the menu uses select
export UKA_LX_TOOLS=/path/to/x86_64/tools      # the names of binary/: make_ext4fs, e2fsdroid, mkfs.erofs, ...
tests/linux/ext4-roundtrip.sh
tests/linux/erofs-roundtrip.sh
sudo tests/linux/partition-search.sh               # chroot: needs root; also needs busybox and bin_utils in UKA_LX_TOOLS
tests/linux/perm-fs-wrapper.sh                     # no root; the cases with real tools need bin_utils with perm_fs (and perm-fs.android) in UKA_LX_TOOLS
tests/linux/sdat-wrapper.sh                        # no root; the cases with real tools need bin_utils with sdat-tools (and sdat-tools, brotli) in UKA_LX_TOOLS
```

Needs bash, python3, `debugfs` (e2fsprogs), `timeout`. Scratch files go to `$UKA_LX_WORK`
(default `$TMPDIR/uka-linux`); the repository is not touched. `UKA_LX_PYROOT` is a folder with
`usr/bin/python3.11` (what `binary/python31` starts); without it the python3 of the machine is used,
which is enough for ext4. The UBIFS flow needs `ubi_reader` in that python.

## Where the tools come from

The names are the ones the scripts call.

| Tool | Source |
|---|---|
| e2fsck, e2fsdroid, img2simg, lpdump, lpmake, lpunpack, make_ext4fs, mke2fs, resize2fs, simg2img, tune2fs, brotli, zstd64, xxd, chunk_split, fuser, otadump7x64, sony_dump, awimage, busybox (static 1.36.1), perm-fs.x64 (as `perm-fs.android`), lz4 (AIK-Linux) | UKL v0.18 (x86_64 Linux) |
| abr, mkfs.erofs, dump.erofs, extract.erofs | the releases of blackeangel/bootimg_repacker and blackeangel/erofs-tools |
| bin_utils, sdat-tools, f2fs_extract | built from blackeangel/utils (for `perm-fs-wrapper.sh` the build must have `perm_fs`: `main` of blackeangel/utils from 2026-12-21 or later; without it that script runs the stub cases only; `sdat-wrapper.sh` needs a build with `sdat-tools`, pull request 4), blackeangel/sdat-tools, blackeangel/f2fs_unpacker. f2fs_extract with one fix: `xattrSlots()` used `i_inline_xattr_size` also on images without the `flexible_inline_xattr` feature, so a file with a hole at its end came out wrong |
| dump.f2fs, mkfs.f2fs, sload.f2fs | built from jaegeuk/f2fs-tools. `write_checkpoint()` (fsck/mount.c) calls `f2fs_finalize_device()`, which closes the device files, and writes the last blocks after that: `sload.f2fs` stops with an assertion (EBADF) at `write_checkpoint:1946`. The test image was made with that call replaced by an fsync loop |
| mkfs.ubifs, ubinize | built from sigma-star/mtd-utils |
| ampack | built from 7Ji/ampack |
| payload-dumper | built from ssut/payload-dumper-go |
| pacextractor | built from divinebird/pacextractor (its command line differs from the one UKA ships) |
| mksh | built from MirBSD/mksh (`Build.sh`), as `/system/bin/sh` |
| avbtool, atrib.py, ubifs_unpack.py | UKA's own, they run under python (`ubifs_unpack.py` needs `ubi_reader`) |

## What was checked by hand (dev 5.40, December 2026)

With the same method as the two scripts: the menu does the work, the answer comes from a tool that
is not UKA's. Inputs are the answers typed into the menu (`\n` is Enter; the numbers are the menu
numbers of this version).

| Flow | Menu input | Looked at with | Result |
|---|---|---|---|
| ext4 sparse / raw / custom / auto size / e2fsdroid | `3 1 1`, then `7 1 1 Enter 1 14` (sparse, original size), `7 2 1 Enter 1 14` (raw), `7 1 4 Enter 1 14` (e2fsdroid) | e2fsck, debugfs | valid, trees identical |
| ext4 with AVB (hashtree, SHA256_RSA2048) | the same builds on an image with a footer | `avbtool verify_image` in a folder of its own | verified. Before `4997e6a` the UUID was put back after the footer and the hash tree no longer matched |
| erofs lz4hc / lz4 / not compressed | `7 1 6 Enter 1 14` | `cmp` after simg2img | byte for byte. zstd: 18 bytes differ (extract.erofs does not report the level and the pcluster size) |
| ext4 <-> erofs | `7 1 7 Enter 1 14`, `7 1 5 Enter 10 1 14` | dump.erofs / extract.erofs, e2fsck | valid, trees identical |
| f2fs -> ext4 | `7 1 8 Enter 10 1 14` | e2fsck, debugfs | valid, tree identical (with `unf2fs.shim`) |
| super A/B (sparse) | unpack `3 1 1 0`, build `7 3 1 14` | lpunpack, lpdump | partitions identical; the attribute `readonly` becomes `none` (pack_super_img writes `attr=none`); an empty `_b` partition made lpmake refuse the build, fixed in `a8e2564` |
| .new.dat, .new.dat.br | unpack `5` / `6`, build `8` / `9` | `sdat_py.py decode`, brotli | the image decoded from the built files is the image of the same tree built sparse |
| boot v2 / v3 | menu 2 (abr) unpack and pack | `cmp` | byte for byte |
| sparse <-> raw | menu 10 | `cmp` | as expected |
| UBIFS | unpack, `7 2 9 14` | ubi_reader (`-k`) | tree and modes identical |

## What could not be checked here

- `mount` / `umount` of images (menu 4): the sandbox kernel had no loop mount and no f2fs.
- bootctl, bootpatch, afptool, img_unpack, img_maker (Rockchip): no x86_64 build.
- The real `unf2fs` (only the test double), SELinux labels on a labelled f2fs image.
- payload.bin, otadump7x64, ampack, sony_dump, awimage with real firmware: only the command line
  UKA uses was compared with the `--help` of the tool.
- pacextractor: the command line differs between the tool UKA ships and the one on GitHub.
